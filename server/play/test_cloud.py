import copy
import json
import unittest
from unittest.mock import patch, MagicMock

from cloud import advance, decode, exchange, identity
from ledger import PREFIX, Rejected, token_hash


class CloudTests(unittest.TestCase):
    def setUp(self):
        self.player = 'a'*64
        self.key = 'b'*64
        self.s = dict(schemaVersion=5, currentPP=0, lastSaveTimestamp=1,
                      cloudRevision=0, cloudPlayer=self.player, cloudEarned=0,
                      cloudSpent=0, gtp=0, purchaseLedger={}, journey=dict(first={}, extras={}))
        self.row = dict(sku=PREFIX+'gtp_small', owner='test')
        self.empty = self.put({})

    def put(self, old):
        return advance(old, copy.deepcopy(self.s), lambda key: self.row)[0]

    def buy(self):
        self.s['purchaseLedger'][self.key] = 'gtp_small'
        self.s['journey']['first']['gtp_small'] = True
        self.s['journey']['extras'][self.key] = 50
        self.s['gtp'] = 100
        return self.put(self.empty)

    def test_purchase_spend_retry_second_pack(self):
        old = self.buy()
        self.s.update(gtp=70, cloudSpent=30)
        old = self.put(old)
        self.assertEqual(self.put(old)['balance'], 70)
        self.s['purchaseLedger']['c'*64] = 'gtp_small'
        self.s.update(gtp=120)
        self.assertEqual(self.put(old)['balance'], 120)

    def test_repeat_bonus(self):
        old = self.buy()
        self.s['purchaseLedger']['c'*64] = 'gtp_small'
        self.s['journey']['extras']['c'*64] = 50
        self.s.update(gtp=200)
        with self.assertRaises(Rejected):
            self.put(old)

    def test_revocation(self):
        old = self.buy()
        self.s['purchaseLedger'][self.key] = 'revoked'
        self.s.update(gtp=0, cloudSpent=100)
        with self.assertRaises(Rejected):
            self.put(old)
        self.row['revoked'] = True
        self.assertEqual(self.put(old)['balance'], 0)

    def test_rollback(self):
        old = self.buy()
        self.s.update(gtp=70, cloudSpent=30)
        old = self.put(old)
        self.s.update(gtp=100, cloudSpent=0)
        with self.assertRaises(Rejected):
            self.put(old)

    def test_corruption(self):
        with self.assertRaises(Rejected):
            decode(json.dumps(dict(format='poop-clicker', payload='{}', sha256=self.key)))

    @patch('cloud.identity', return_value='a'*64)
    def test_stale_writer_and_confused_account(self, _):
        db, fs = MagicMock(), MagicMock()
        fs.transactional.side_effect = lambda fn: fn
        doc = db.collection.return_value.document.return_value
        doc.get.return_value.to_dict.return_value = dict(revision=3, blob='kept')
        data = dict(code='test', base=1, blob='empty', player=self.player)
        self.assertEqual(exchange(db, None, fs, data)['blob'], 'kept')
        db.transaction.return_value.set.assert_not_called()
        data['player'] = self.key
        with self.assertRaises(Rejected):
            exchange(db, None, fs, data)

    @patch.dict('os.environ', PGS_CLIENT_ID='id', PGS_SECRET='test')
    @patch('cloud.requests.get')
    @patch('cloud.requests.post')
    def test_verified_identity(self, post, get):
        post.return_value.status_code = get.return_value.status_code = 200
        post.return_value.json.return_value = {'access_token': 'fixture'}
        get.return_value.json.return_value = {'player_id': 'example'}
        self.assertEqual(identity('code'), token_hash('pgs:example'))
        get.return_value.status_code = 403
        with self.assertRaises(Rejected):
            identity('code')

    def test_refund_debt_and_repayment(self):
        old = self.buy()
        second = 'c'*64
        self.s['purchaseLedger'][second] = 'gtp_small'
        self.s.update(gtp=27, cloudSpent=123)
        old = self.put(old)
        self.s['purchaseLedger'][second] = 'revoked'
        self.row['revoked'] = True
        self.s.update(gtp=0, cloudSpent=150)
        with self.assertRaises(Rejected):
            self.put(old)
        self.s.update(gtp=-23, cloudSpent=173)
        old = self.put(old)
        self.assertEqual(self.put(old)['balance'], -23)
        self.s.update(gtp=-13, cloudEarned=10)
        old = self.put(old)
        self.assertEqual(old['balance'], -13)
        self.row['revoked'] = False
        self.s['purchaseLedger']['d'*64] = 'gtp_small'
        self.s.update(gtp=37)
        self.assertEqual(self.put(old)['balance'], 37)

    def test_no_debt_from_normal_spending(self):
        self.s.update(gtp=-1, cloudSpent=1)
        with self.assertRaises(Rejected):
            self.put(self.empty)

    def envelope(self):
        payload = json.dumps(self.s)
        return json.dumps(dict(format='poop-clicker', payload=payload, sha256=token_hash(payload)))

    def enable_era(self):
        self.s.update(schemaVersion=6, era=dict(chapter=1, current=1, rooms=[1],
                      discovered=[1], generators=['era_leaves'], total=0, scientific=False,
                      rewards=[]))

    def test_r02_stale_v6_cannot_replace_new_flood(self):
        self.enable_era()
        self.s.update(cloudRevision=1, flushCount=19)
        self.s['era'].update(chapter=2, current=30, total=119, rooms=list(range(26, 31)),
                             discovered=list(range(1, 31)), generators=['era_steam'])
        new = copy.deepcopy(self.s)
        new['flushCount'] = 20
        new['era'].update(current=31, total=120, rooms=list(range(26, 32)),
                          discovered=list(range(1, 32)), generators=['era_steam', 'era_piston'])
        self.check_v6_conflict(new)

    def test_r03_stale_v6_cannot_replace_third_prestige(self):
        self.check_prestige_conflict(3, 72, 'era_probe')

    def test_r04_stale_v6_cannot_replace_fourth_prestige(self):
        self.check_prestige_conflict(4, 98, 'era_relay')

    def check_prestige_conflict(self, chapter, seat, generator):
        self.enable_era()
        self.s.update(cloudRevision=1, flushCount=100, gtp=477, cloudEarned=500, cloudSpent=23)
        self.s['journey'].update(cycles=chapter - 1, gpTotal=5 * (chapter - 1))
        first = chapter * 25 + 1
        self.s['era'].update(chapter=chapter, current=seat, total=100 * chapter,
                             rooms=list(range(first - 25, first)), discovered=list(range(1, first)),
                             generators=[generator], rewards=[125, 150, 175, 200, 225, 250])
        new = copy.deepcopy(self.s)
        new['flushCount'] = 0
        new['journey'].update(cycles=chapter, gpTotal=5 * chapter)
        new['era'].update(chapter=chapter + 1, current=first, rooms=[first], discovered=list(range(1, first + 1)))
        self.check_v6_conflict(new)

    @patch('cloud.identity', return_value='a'*64)
    def check_v6_conflict(self, new, _):
        db, fs = MagicMock(), MagicMock()
        fs.transactional.side_effect = lambda fn: fn
        doc = db.collection.return_value.document.return_value
        tx = db.transaction.return_value
        old = self.put(self.empty)
        old['blob'] = self.envelope()
        doc.get.return_value.to_dict.return_value = old
        self.s['cloudRevision'] = old['revision']
        stale = dict(player=self.player, code='test', base=old['revision'], blob=self.envelope())
        self.s = new
        self.s['cloudRevision'] = old['revision']
        fresh = self.envelope()
        result = exchange(db, None, fs, dict(stale, blob=fresh))
        self.assertEqual(result, dict(player=self.player, revision=3, saved=True))
        doc.get.return_value.to_dict.return_value = tx.set.call_args.args[1]
        tx.set.reset_mock()
        self.assertEqual(exchange(db, None, fs, stale), dict(player=self.player, revision=3, blob=fresh))
        tx.set.assert_not_called()

    def test_prestige_preserves_wallet_and_receipts(self):
        record = self.buy()
        self.enable_era()
        for chapter, flush, current, earned in ((2, 90, 45, 100), (2, 100, 50, 250),
                                               (3, 0, 51, 250), (3, 50, 62, 500), (3, 100, 75, 500),
                                               (4, 0, 76, 500), (4, 100, 100, 500),
                                               (5, 0, 101, 500), (5, 100, 125, 500)):
            total = (chapter - 1) * 100 + flush
            self.s.update(cloudRevision=record['revision'], flushCount=flush,
                          cloudEarned=earned, gtp=100 + earned)
            self.s['journey']['cycles'] = chapter - 1
            self.s['era'].update(chapter=chapter, current=current, total=total,
                                 rooms=list(range((chapter - 1) * 25 + 1, current + 1)),
                                 discovered=list(range(1, current + 1)),
                                 rewards=list(range(125, min(total, 250) + 1, 25)))
            accepted = decode(self.envelope())
            record, claimed = advance(record, accepted, lambda _: self.fail('unexpected receipt'))
            self.assertEqual(claimed, [])
            self.assertEqual(record['balance'], 100 + earned)
            self.assertEqual(record['schemaVersion'], 6)
            self.assertEqual(record['receipts'], {self.key: 'gtp_small'})

    def test_era_wallet_and_receipt_upgrade(self):
        old = self.buy()
        old.pop('schemaVersion')  # Before schema markers were stored alongside revisions.
        old['blob'] = self.envelope()
        self.enable_era()
        saved = self.put(old)
        self.assertEqual(saved['schemaVersion'], 6)
        self.assertEqual(saved['receipts'], old['receipts'])
        self.assertEqual(saved['balance'], 100)
        self.s['purchaseLedger'][self.key] = 'revoked'
        self.row['revoked'] = True
        self.s.update(gtp=-20, cloudSpent=120)
        self.assertEqual(self.put(saved)['balance'], -20)
        self.assertEqual(decode(self.envelope())['gtp'], -20)

    def test_reject_invalid_era_envelopes(self):
        self.enable_era()
        for field in list(self.s['era']):
            value = self.s['era'].pop(field)
            with self.subTest(field=field), self.assertRaises(Rejected):
                decode(self.envelope())
            self.s['era'][field] = value
        for version in (5, 7, 6.5):
            self.s['schemaVersion'] = version
            with self.subTest(version=version), self.assertRaises(Rejected):
                decode(self.envelope())
        self.s['schemaVersion'] = 6
        del self.s['era']
        with self.assertRaises(Rejected):
            decode(self.envelope())

    @patch('cloud.identity', return_value='a'*64)
    def test_v5_device_cannot_replace_v6_even_with_current_revision(self, _):
        db, fs = MagicMock(), MagicMock()
        fs.transactional.side_effect = lambda fn: fn
        doc = db.collection.return_value.document.return_value
        doc.get.return_value.to_dict.return_value = self.empty
        self.s['cloudRevision'] = self.empty['revision']
        self.enable_era()
        blob = self.envelope()
        data = dict(code='test', base=1, blob=blob, player=self.player)
        self.assertTrue(exchange(db, None, fs, data)['saved'])
        tx = db.transaction.return_value
        record = tx.set.call_args.args[1]
        self.assertEqual(record['schemaVersion'], 6)
        tx.reset_mock()
        doc.get.return_value.to_dict.return_value = record
        del self.s['era']
        self.s['schemaVersion'] = 5
        data['blob'] = self.envelope()
        self.assertEqual(exchange(db, None, fs, data)['blob'], blob)
        data['base'] = self.s['cloudRevision'] = 2
        data['blob'] = self.envelope()
        with self.assertRaises(Rejected):
            exchange(db, None, fs, data)
        record.pop('schemaVersion')
        with self.assertRaises(Rejected):
            exchange(db, None, fs, data)
        tx.set.assert_not_called()

    def test_legacy_first_bonus_and_negative_snapshot(self):
        old = self.buy()
        old.pop('packExtras')
        old['blob'] = self.envelope()
        self.s['journey']['extras'].clear()
        self.s['purchaseLedger'][self.key] = 'revoked'
        self.row['revoked'] = True
        self.s.update(gtp=50, cloudSpent=50)
        with self.assertRaises(Rejected):
            self.put(old)
        self.s.update(gtp=-73, cloudSpent=173)
        self.assertEqual(self.put(old)['balance'], -73)
        self.assertEqual(decode(self.envelope())['gtp'], -73)
        for field in ('cloudEarned', 'cloudSpent', 'cloudRevision'):
            with self.subTest(field=field), self.assertRaises(Rejected):
                self.s[field] = -1
                decode(self.envelope())
            self.s[field] = 0

    def test_packs_v2(self):
        for size, base, total in [('small', 30, 35), ('medium', 80, 92), ('large', 180, 207),
                                  ('huge', 380, 437), ('mega', 800, 920)]:
            with self.subTest(size=size):
                self.setUp()
                family = 'gtp_' + size
                sku = family + '_v2'
                self.row.update(sku=PREFIX + family, packVersion=2)
                self.s['purchaseLedger'][self.key] = sku
                self.s['journey']['first'][family] = True
                self.s['journey']['extras'][self.key] = base
                self.s.update(gtp=2*base)
                with self.assertRaises(Rejected):
                    self.put(self.empty)
                self.s['journey']['extras'][self.key] = total - base
                self.s.update(gtp=total)
                old = self.put(self.empty)
                self.s['purchaseLedger']['c'*64] = sku
                self.s.update(gtp=total + base)
                old = self.put(old)
                self.row['revoked'] = True
                self.s['purchaseLedger'][self.key] = 'revoked'
                self.s['journey']['extras'].clear()
                self.s.update(gtp=base, cloudSpent=total)
                self.assertEqual(self.put(old)['balance'], base)

    def test_old_pack_consumes_new_bonus(self):
        old = self.buy()
        self.row.update(sku=PREFIX + 'gtp_small', packVersion=2)
        key = 'c'*64
        self.s['purchaseLedger'][key] = 'gtp_small_v2'
        self.s['journey']['extras'][key] = 5
        self.s.update(gtp=135)
        with self.assertRaises(Rejected):
            self.put(old)
        del self.s['journey']['extras'][key]
        self.s.update(gtp=130)
        self.assertEqual(self.put(old)['balance'], 130)
