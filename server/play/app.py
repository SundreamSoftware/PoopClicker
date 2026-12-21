"""Cloud Run. Use runtime identity only. Never log Play URLs, headers or payloads."""
import os
import cloud
import sys
import hashlib
from datetime import datetime, timezone
import logging
from functools import lru_cache

import firebase_admin
import google.auth
from firebase_admin import app_check, firestore
from flask import Flask, request
from google.api_core.exceptions import AlreadyExists
from google.auth.transport.requests import AuthorizedSession
from google.auth import impersonated_credentials
from werkzeug.exceptions import HTTPException

from ledger import PACKAGE, Rejected, poll, sync, transact

app = Flask(__name__)
app.config['MAX_CONTENT_LENGTH'] = 1200000
# urllib3 retry warnings may contain the request path, including a purchase token.
logging.getLogger('urllib3').disabled = True
logging.getLogger('urllib3.connectionpool').setLevel(logging.CRITICAL)
firebase_admin.initialize_app()


class Ledger:
    def __init__(self):
        self.db = firestore.client()
        self.rows = self.db.collection('poopclicker_play_v1')

    def reserve(self, key, initial):
        try:
            self.rows.document(key).create({**initial, 'created': firestore.SERVER_TIMESTAMP})
        except AlreadyExists:
            pass  # The first order owns the record. Read it again before delivery.

    def mark(self, key, field):
        self.rows.document(key).set({field: True, 'updated': firestore.SERVER_TIMESTAMP}, merge=True)

    def get(self, key):
        return self.rows.document(key).get().to_dict()

    def read_many(self, keys):
        for snap in self.db.get_all([self.rows.document(k) for k in keys]):
            if snap.exists:
                yield snap.id, snap.to_dict()


@lru_cache(maxsize=1)
def store():
    return Ledger()


@lru_cache(maxsize=1)
def session():
    source, _ = google.auth.default(scopes=['https://www.googleapis.com/auth/cloud-platform'])
    credentials = impersonated_credentials.Credentials(
        source_credentials=source, target_principal=os.environ['PLAY_RECEIPT_ACCOUNT'],
        target_scopes=['https://www.googleapis.com/auth/androidpublisher'], lifetime=1200)
    return AuthorizedSession(credentials)


def play(method, url, params=None):
    response = session().request(method, url, params=params, timeout=12, allow_redirects=False)
    if response.status_code in (400, 404, 410):
        raise Rejected()
    if response.status_code not in (200, 204):
        raise RuntimeError('Play unavailable')
    return response.json() if method == 'GET' else {}


def heartbeat():
    return store().db.collection('poopclicker_jobs').document('voided_v1')


def billing_enabled():
    return os.getenv('BILLING_ENABLED') == 'true' and bool(os.getenv('PLAY_RECEIPT_ACCOUNT'))


@app.get('/live')
def live():
    return {'package': PACKAGE, 'billing_enabled': billing_enabled()}


@app.get('/health')
def health():
    if not billing_enabled():
        return {'configured': False, 'error': 'billing_disabled'}, 503
    try:
        record = heartbeat().get().to_dict()
        recent = record and (datetime.now(timezone.utc) - record['last_ok']).total_seconds() < 86400
        if not recent or record['account'] != os.environ['PLAY_RECEIPT_ACCOUNT']:
            return {}, 503
    except Exception:
        return {}, 503
    return {'package': PACKAGE, 'version': 1, 'configured': bool(os.environ.get('FIREBASE_APP_ID')),
            'app': hashlib.sha256(os.environ.get('FIREBASE_APP_ID', '').encode()).hexdigest()}


@app.post('/<op>')
def handle(op):
    if op != "cloud":
        request.max_content_length = 16384
    if op not in ('verify', 'settle', 'sync', 'cloud'):
        return {}, 404
    if not billing_enabled():
        return {'error': 'billing_disabled'}, 503
    token = request.headers.get('X-Firebase-AppCheck')
    if not token:
        return {}, 403
    try:
        claims = app_check.verify_token(token)
        expected = os.environ.get('FIREBASE_APP_ID')
        if not expected or claims.get('app_id') != expected:
            return {}, 403
    except Exception:
        return {}, 403
    try:
        data = request.get_json()
        if not isinstance(data, dict):
            return {}, 400
        if op == 'cloud':
            if not os.getenv('PGS_SECRET') or not os.getenv('PGS_CLIENT_ID'):
                return {}, 503
            try:
                return cloud.exchange(store().db, store().rows, firestore, data)
            except (ValueError, KeyError, TypeError, AttributeError):
                return {}, 400
        if op == 'sync':
            return sync(data, store())
        return transact(op, data, play, store())
    except (Rejected, HTTPException):
        return {}, 400
    except Exception:
        app.logger.error('Purchase service unavailable')
        return {}, 503


@app.after_request
def no_cache(response):
    response.headers['Cache-Control'] = 'no-store'
    return response


if __name__ == '__main__':
    if sys.argv[1:] != ['refunds']:
        sys.exit('Use gunicorn app:app or python app.py refunds')
    try:
        count = poll(play, store())
        heartbeat().set({'last_ok': firestore.SERVER_TIMESTAMP, 'account': os.environ['PLAY_RECEIPT_ACCOUNT']})
        print('Voided purchases processed', count)
    except Exception:
        sys.exit('Refund reconciliation failed')
