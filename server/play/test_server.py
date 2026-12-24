import copy
import json
import os
import unittest
from pathlib import Path
from unittest.mock import patch
from datetime import datetime, timezone, timedelta

import app
from ledger import CONSUMABLES, DURABLES, PREFIX, Rejected, poll, sync, transact, token_hash


class MemoryLedger(dict):
    def reserve(self, key, initial):
        self.setdefault(key, initial)

    def mark(self, key, field):
        self.setdefault(key, {})[field] = True

    def read_many(self, keys):
        return [(key, self[key]) for key in keys if key in self]


class Verification(unittest.TestCase):
    def setUp(self):
        self.db = MemoryLedger()
        self.owner = 'b' * 64
        self.token = 'offline-test-order'
        self.key = token_hash(self.token)
        self.data = {'token': self.token, 'owner': self.owner, 'sku': PREFIX+'gtp_small'}
        self.item = {'productId': self.data['sku'], 'productOfferDetails': {
            'quantity': 1, 'refundableQuantity': 1, 'consumptionState': 'CONSUMPTION_STATE_YET_TO_BE_CONSUMED'}}
        self.body = {'productLineItem': [self.item], 'obfuscatedExternalAccountId': self.owner,
                     'purchaseStateContext': {'purchaseState': 'PURCHASED'},
                     'acknowledgementState': 'ACKNOWLEDGEMENT_STATE_PENDING'}
        self.calls = []

    def api(self, method, url):
        self.calls.append((method, url))
        return copy.deepcopy(self.body)

    def call(self, operation='verify'):
        return transact(operation, self.data, self.api, self.db)

    def test_catalog(self):
        catalog = Path(__file__).parents[2] / 'godot/data/catalog.json'
        items = json.loads(catalog.read_text())['IAP_PRODUCTS']
        items += json.loads((catalog.parent / "balance/expansion.json").read_text())["offers"]
        packs = json.loads((catalog.parent / "balance/gtp_packs.json").read_text())
        from cloud import GRANTS
        for sku, pack in packs.items():
            self.assertIn(PREFIX + sku, CONSUMABLES)
            self.assertEqual(GRANTS[sku + '_v2'], pack['gtp'])
        self.assertEqual(CONSUMABLES, {x['storeId'] for x in items if x['kind'] == 'consumable'})
        self.assertEqual(DURABLES, {x['storeId'] for x in items if x['kind'] != 'consumable'})

    def test_expansion_product_delivery(self):
        for suffix in ('gtp_small', 'gtp_medium', 'gtp_large', 'gtp_huge', 'gtp_mega',
                       'plumber_pass', 'mega_bundle', 'plumber_premium',
                       'auto_buy_1', 'auto_buy_2', 'cosmic_lord', 'starter_pack'):
            with self.subTest(sku=suffix):
                self.calls.clear()
                self.data['sku'] = self.item['productId'] = PREFIX + suffix
                self.data['token'] = 'offline-order-' + suffix
                self.assertTrue(self.call()['credit'])
                self.call('settle')
                method = ':consume' if PREFIX + suffix in CONSUMABLES else ':acknowledge'
                self.assertTrue(self.calls[-1][1].endswith(method))
                self.call('settle')
                self.assertEqual(sum(m == 'POST' for m, _ in self.calls), 1)
                self.db.mark(token_hash(self.data['token']), 'revoked')
                self.assertRaises(Rejected, self.call)

    def test_pack_version_from_play(self):
        self.body['obfuscatedExternalProfileId'] = token_hash(self.owner + ':gtp2')
        self.assertEqual(self.call()['packVersion'], 2)
        self.body.pop('obfuscatedExternalProfileId')
        self.assertRaises(Rejected, self.call)
        self.data['token'] = 'old-pending'
        self.assertEqual(self.call()['packVersion'], 1)

    def test_verify_then_settle_only_once(self):
        self.assertRaises(Rejected, self.call, 'settle')
        self.assertTrue(self.call()['credit'])
        self.assertTrue(self.call()['credit'])  # uncommitted crash retry, same installation
        self.assertTrue(all(call[0] == 'GET' for call in self.calls))
        self.call('settle')
        self.call('settle')
        self.assertEqual(sum(url.endswith(':consume') for _, url in self.calls), 1)
        self.assertRaises(Rejected, self.call)
        self.assertNotIn(self.token, repr(self.db))

    def test_restore_durable_no_recredit(self):
        self.data['sku'] = self.item['productId'] = PREFIX+'toilet_tycoon_pack'
        self.assertTrue(self.call()['credit'])
        self.call('settle')
        self.assertTrue(self.calls[-1][1].endswith(':acknowledge'))
        self.data['owner'] = 'c' * 64
        self.assertRaises(Rejected, self.call)
        self.body['acknowledgementState'] = 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED'
        self.assertFalse(self.call()['credit'])

    def test_rejections_before_reservation(self):
        original = self.body
        for changes in [{'obfuscatedExternalAccountId': 'c'*64}, {'productLineItem': []},
                        {'purchaseStateContext': {'purchaseState': 'PENDING'}},
                        {'purchaseStateContext': {'purchaseState': 'CANCELLED'}},
                        {'productLineItem': [self.item, self.item]}, {'acknowledgementState': 'unknown'}]:
            self.body = {**original, **changes}
            self.assertRaises(Rejected, self.call)
        self.body = original
        for k, v in [('quantity', 2), ('refundableQuantity', 0), ('consumptionState', 'CONSUMPTION_STATE_CONSUMED')]:
            with patch.dict(self.item['productOfferDetails'], {k: v}):
                self.assertRaises(Rejected, self.call)
        self.data['sku'] = PREFIX+'gtp_mega'
        self.assertRaises(Rejected, self.call)
        self.assertFalse(self.db)

    def test_refund_reconcile_pagination_and_replay(self):
        self.call()
        def page(method, url, params):
            if params.get('token') == 'second':
                return {'voidedPurchases': [{'purchaseToken': self.token}]}
            return {'tokenPagination': {'nextPageToken': 'second'}}
        self.assertEqual(poll(page, self.db), 1)
        self.assertEqual(poll(page, self.db), 1)
        self.assertRaises(Rejected, self.call)
        self.assertRaises(Rejected, self.call, 'settle')
        result = sync({'hashes': [self.key, self.key]}, self.db)
        self.assertEqual(result['revoked'], [{'sku': self.data['sku'], 'digest': self.key}])
        self.assertRaises(Rejected, sync, {'hashes': [self.key]*101}, self.db)

    def test_disabled(self):
        client = app.app.test_client()
        for flag in ('false', '', 'True'):
            with patch.dict(os.environ, BILLING_ENABLED=flag, PLAY_RECEIPT_ACCOUNT='fixture'), patch.object(
                    app, 'store') as db, patch.object(app, 'session') as api, patch.object(
                    app, 'app_check') as auth, patch.object(app, 'heartbeat') as beat:
                self.assertFalse(client.get('/live').get_json()['billing_enabled'])
                self.assertEqual(client.get('/health').status_code, 503)
                for op in ('verify', 'settle', 'sync'):
                    response = client.post('/'+op, headers={'X-Firebase-AppCheck':'fixture'}, json={})
                    self.assertEqual(response.status_code, 503)
                    self.assertEqual(response.get_json()['error'], 'billing_disabled')
                for dep in (db, api, auth, beat):
                    dep.assert_not_called()
                auth.verify_token.assert_not_called()

    @patch.dict(os.environ, BILLING_ENABLED='true', PLAY_RECEIPT_ACCOUNT='fixture')
    def test_attestation_and_no_token_leak(self):
        client = app.app.test_client()
        self.assertEqual(client.post('/verify', json=self.data).status_code, 403)
        client.environ_base['HTTP_X_FIREBASE_APPCHECK'] = 'non-network-test'
        with patch.dict(os.environ, FIREBASE_APP_ID='fixture'), patch.object(
                app.app_check, 'verify_token', return_value={'app_id': 'wrong'}) as auth:
            self.assertEqual(client.post('/verify', json=self.data).status_code, 403)
            auth.return_value = {'app_id': 'fixture'}
            with patch.object(app, 'store', return_value=self.db), patch.object(
                    app, 'play', side_effect=RuntimeError(self.token)), self.assertLogs(app.app.logger) as logs:
                response = client.post('/verify', json=self.data)
                self.assertEqual(response.status_code, 503)
                self.assertNotIn(self.token, str(response.data) + str(logs.output))

    @patch.dict(os.environ, BILLING_ENABLED='true')
    def test_release_health_requires_fresh_refund_worker(self):
        client = app.app.test_client()
        with patch.dict(os.environ, FIREBASE_APP_ID='fixture', PLAY_RECEIPT_ACCOUNT='worker'), patch.object(
                app, 'heartbeat') as beat:
            record = beat.return_value.get.return_value.to_dict
            record.return_value = None
            self.assertEqual(client.get('/health').status_code, 503)
            record.return_value = {'last_ok': datetime.now(timezone.utc) - timedelta(days=2), 'account': 'worker'}
            self.assertEqual(client.get('/health').status_code, 503)
            record.return_value['last_ok'] = datetime.now(timezone.utc)
            self.assertEqual(client.get('/health').get_json()['app'], token_hash('fixture'))
