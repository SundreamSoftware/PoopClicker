"""One authoritative revision per verified Play Games player. No OAuth tokens at rest."""
import json
import os

import requests

from ledger import DIGEST, PREFIX, require, token_hash

GRANTS = dict(gtp_small=50, gtp_medium=180, gtp_large=350, gtp_huge=800,
              gtp_mega=2000,
              gtp_small_v2=30, gtp_medium_v2=80, gtp_large_v2=180, gtp_huge_v2=380,
              gtp_mega_v2=800, starter_pack=150, toilet_tycoon_pack=250, cosmic_lord=200, mega_bundle=500)


def identity(code):
    require(isinstance(code, str) and 1 <= len(code) <= 4096)
    response = requests.post('https://oauth2.googleapis.com/token', data={
        'client_id': os.environ['PGS_CLIENT_ID'], 'client_secret': os.environ['PGS_SECRET'],
        'code': code, 'grant_type': 'authorization_code', 'redirect_uri': ''
    }, timeout=8, allow_redirects=False)
    require(response.status_code == 200)
    verified = requests.get('https://games.googleapis.com/games/v1/applications/98121133899/verify',
                            headers={'Authorization': 'Bearer ' + response.json()['access_token']},
                            timeout=8, allow_redirects=False)
    require(verified.status_code == 200)
    player = verified.json().get('player_id')
    require(isinstance(player, str) and player)
    return token_hash('pgs:' + player)


def decode(blob):
    require(isinstance(blob, str) and 0 < len(blob.encode()) <= 512000)
    envelope = json.loads(blob)
    require(envelope['format'] == 'poop-clicker' and
            token_hash(envelope['payload']) == envelope['sha256'])
    state = json.loads(envelope['payload'])
    version = state.get('schemaVersion')
    require(type(version) is int and version in (5, 6))
    require('currentPP' in state and 'lastSaveTimestamp' in state)
    if version == 6:
        # Reject malformed campaign envelopes before replacing a usable slot.
        # Detailed unlock and catalog validation belongs to the game.
        era = state.get('era')
        require(isinstance(era, dict) and isinstance(era.get('scientific'), bool))
        for field in ('chapter', 'current', 'total'):
            require(type(era.get(field)) is int and 0 <= era[field] < 2**53)
        require(era['chapter'] > 0 and era['current'] > 0)
        for field in ('rooms', 'discovered', 'rewards', 'generators'):
            require(isinstance(era.get(field), list))
        require(era['current'] in era['rooms'])
    else:
        require('era' not in state)
    require(type(state['gtp']) is int and abs(state['gtp']) < 2**53)
    for field in ('cloudEarned', 'cloudSpent', 'cloudRevision'):
        require(type(state[field]) is int and 0 <= state[field] < 2**53)
    require(isinstance(state['purchaseLedger'], dict))
    return state


def advance(old, state, lookup):
    # Older records predate v6. A current revision alone does not grant an
    # older client permission to replace a newer save format.
    saved = {}
    if old.get('blob') and ('schemaVersion' not in old or 'packExtras' not in old):
        saved = decode(old['blob'])
    require(state['schemaVersion'] >= old.get('schemaVersion', saved.get('schemaVersion', 5)))
    # The migration baseline is a local balance, never a new Play entitlement.
    previous = old.get('receipts', {})
    receipts = state['purchaseLedger']
    require(previous.keys() <= receipts.keys())
    first = set(old.get('first', []))
    require(first <= state['journey']['first'].keys())
    grant = 0
    refunded = 0
    # Older revisions kept the credited pack bonus only in the saved envelope.
    extras = old.get('packExtras')
    if extras is None:
        extras = {}
        if saved:
            extras = {key: value for key, value in saved['journey']['extras'].items()
                      if previous.get(key, '').startswith('gtp_')}
    extras = dict(extras)
    claimed = []
    # Godot serializes dictionary keys alphabetically, not in purchase order.
    bonus = state['journey']['extras']
    for digest in sorted(receipts, key=lambda key: key not in bonus):
        entry = receipts[digest]
        require(DIGEST.fullmatch(digest))
        if previous.get(digest) == entry and digest in previous:
            continue
        row = lookup(digest)
        require(row)
        if entry == 'revoked':
            require(row.get('revoked'))
            # A restored entitlement never delivered currency on this save.
            prior = previous.get(digest)
            if prior in GRANTS:
                refunded += GRANTS[prior] + extras.pop(digest, 0)
            continue
        require(not row.get('revoked'))
        if digest in previous:
            require(entry == previous[digest] + ':restored')
        sku = entry.removesuffix(':restored')
        require(row['sku'] == PREFIX + sku.removesuffix('_v2'))
        if sku.startswith('gtp_'):
            require(row.get('packVersion', 1) == (2 if sku.endswith('_v2') else 1))
        if entry != sku:
            continue
        require(digest not in previous)
        claimed.append(digest)
        value = GRANTS.get(sku, 0)
        if sku.startswith('gtp_'):
            extra = state['journey']['extras'].get(digest, 0)
            require(sku in GRANTS)
            family = sku.removesuffix('_v2')
            expected = (value * 15 + 99) // 100 if sku.endswith('_v2') else value
            require(extra in (0, expected) and (not extra or family not in first))
            if old and family not in first:
                require(extra == expected)
            first.add(family)
            if extra:
                extras[digest] = extra
            value += extra
        grant += value
    require(first <= state['journey']['first'].keys())
    earned, spent = state['cloudEarned'], state['cloudSpent']
    if old:
        require(earned >= old['earned'] and spent >= old['spent'] + refunded)
        # Ordinary purchases cannot create or deepen debt.
        require(state['gtp'] >= min(0, old['balance']) - refunded)
        require(state['gtp'] == old['balance'] + grant + earned - old['earned'] - spent + old['spent'])
    return dict(schemaVersion=state['schemaVersion'], balance=state['gtp'],
                packExtras=extras, earned=earned, spent=spent, receipts=receipts,
                first=list(state['journey']['first']), revision=old.get('revision', 0)+1), claimed


def exchange(db, rows, firestore, data):
    player = identity(data['code'])
    require(data.get('player', '') in ('', player))
    doc = db.collection('pc_saves_v1').document(player)

    @firestore.transactional
    def commit(tx):
        old = doc.get(transaction=tx).to_dict() or {}
        version = old.get('revision', 0)
        if 'blob' not in data or data['base'] != version:
            return dict(player=player, revision=version, blob=old.get('blob', ''))
        state = decode(data['blob'])
        require(state['cloudRevision'] == version)
        require(state['cloudPlayer'] == player or (not version and not state['cloudPlayer']))

        def lookup(key):
            row = rows.document(key).get(transaction=tx).to_dict()
            if row and row.get('player') != player:
                require('player' not in row and row['owner'] == data['owner'])
            return row

        record, claimed = advance(old, state, lookup)
        for key in claimed:
            tx.update(rows.document(key), {'player': player})
        tx.set(doc, dict(record, blob=data['blob']))
        return dict(player=player, revision=version+1, saved=True)

    return commit(db.transaction())
