"""One-time, single-quantity Play products. No raw tokens in the ledger."""
import hashlib
import re
from urllib.parse import quote

PACKAGE = 'pl.sundreamsoftware.poopclicker'
PREFIX = PACKAGE + '.'
CONSUMABLES = {PREFIX + 'gtp_' + size for size in ('small', 'medium', 'large', 'huge', 'mega')}
CONSUMABLES.add(PREFIX + "plumber_pass")
DURABLES = {PREFIX + k for k in ('remove_ads', 'toilet_tycoon_pack', 'convenience_pack',
                                 'starter_pack', 'auto_buy_1', 'auto_buy_2', 'plumber_premium', 'cosmic_lord', 'mega_bundle')}
DIGEST = re.compile('[0-9a-f]{64}')
ROOT = f'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PACKAGE}/purchases'


class Rejected(Exception):
    pass


def require(condition):
    if not condition:
        raise Rejected()


def token_hash(token):
    return hashlib.sha256(token.encode()).hexdigest()


def validate(body, sku, owner):
    require(body.get('purchaseStateContext', {}).get('purchaseState') == 'PURCHASED')
    lines = body.get('productLineItem', [])
    require(len(lines) == 1 and lines[0].get('productId') == sku)
    details = lines[0].get('productOfferDetails', {})
    require(details.get('quantity') == 1 and details.get('refundableQuantity') == 1)
    require(details.get('consumptionState') == 'CONSUMPTION_STATE_YET_TO_BE_CONSUMED')
    status = body.get('acknowledgementState')
    require(status in ('ACKNOWLEDGEMENT_STATE_PENDING', 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED'))
    acknowledged = status == 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED'
    # An acknowledged durable can be restored on a new install without its one-off currency.
    if not acknowledged or sku in CONSUMABLES:
        require(body.get('obfuscatedExternalAccountId') == owner)
    return acknowledged


def transact(op, data, api, ledger):
    sku, token, owner = (data.get(key) for key in ('sku', 'token', 'owner'))
    require(isinstance(sku, str) and sku in CONSUMABLES | DURABLES)
    require(isinstance(token, str) and 8 <= len(token) <= 4096 and token.isascii()
            and token.isprintable() and token.strip() == token)
    require(isinstance(owner, str) and DIGEST.fullmatch(owner))
    digest = token_hash(token)
    encoded = quote(token, safe='')
    body = api('GET', f'{ROOT}/productsv2/tokens/{encoded}')
    acknowledged = validate(body, sku, owner)
    version = 1
    if sku.startswith(PREFIX + 'gtp_') and body.get('obfuscatedExternalProfileId'):
        require(body['obfuscatedExternalProfileId'] == token_hash(owner + ':gtp2'))
        version = 2
    if op == 'verify':
        ledger.reserve(digest, {'sku': sku, 'owner': owner, 'settled': acknowledged,
                                'packVersion': version, 'test': 'testPurchaseContext' in body})
    row = ledger.get(digest)
    require(row and row.get('sku') == sku and not row.get('revoked'))
    require(row['owner'] == owner or (acknowledged and sku in DURABLES))
    if op == 'verify':
        require(not (row['settled'] and sku in CONSUMABLES))
        require(row.get('packVersion', 1) == version)
        return dict(verified=True, digest=digest, sku=sku, packVersion=version, credit=not acknowledged and not row['settled'])
    require(op == 'settle')
    if not row['settled']:
        method = 'consume' if sku in CONSUMABLES else 'acknowledge'
        if sku in CONSUMABLES or not acknowledged:
            api('POST', f'{ROOT}/products/{sku}/tokens/{encoded}:{method}')
        ledger.mark(digest, 'settled')
    return {'settled': True}


def poll(api, ledger):
    # Play's rolling 30-day window is intentional. Replaying a page is harmless.
    params = {'type': 0, 'maxResults': 1000, 'includeQuantityBasedPartialRefund': 'true'}
    seen = set()
    count = 0
    while True:
        page = api('GET', ROOT + '/voidedpurchases', params)
        for record in page.get('voidedPurchases', []):
            token = record.get('purchaseToken')
            require(isinstance(token, str) and token)
            # Tombstones also prevent a concurrent verify from recreating a refunded record.
            ledger.mark(token_hash(token), 'revoked')
            count += 1
        cursor = page.get('tokenPagination', {}).get('nextPageToken')
        if not cursor:
            return count
        require(cursor not in seen)
        seen.add(cursor)
        params = dict(params, token=cursor)


def sync(data, ledger):
    hashes = data.get('hashes')
    require(isinstance(hashes, list) and 1 <= len(hashes) <= 100 and
            all(isinstance(h, str) and DIGEST.fullmatch(h) for h in hashes))
    return {'revoked': [{'digest': key, 'sku': row['sku']}
                        for key, row in ledger.read_many(set(hashes))
                        if row.get('revoked') and row.get('sku') in DURABLES | CONSUMABLES]}
