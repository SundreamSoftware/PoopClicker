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
