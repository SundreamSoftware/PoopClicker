"""Publish exclusively to Play internal. Never print HTTP bodies, tokens or headers."""
import hashlib
import json
import os
import re
import sys
import urllib.request
from pathlib import Path
from urllib.error import HTTPError, URLError

from prepare import PACKAGE, require, approved

AAB = Path('artifacts/godot/aab/PoopClicker.aab')
HOST = 'https://androidpublisher.googleapis.com'
EDITS = '/androidpublisher/v3/applications/' + PACKAGE + '/edits'


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def fetch(url, method='GET', payload=None, auth=None, timeout=30):
    headers = {'Accept': 'application/json'}
    if auth:
        headers['Authorization'] = 'Bearer ' + auth
    if isinstance(payload, bytes):
        headers['Content-Type'] = 'application/octet-stream'
    elif payload is not None:
        headers['Content-Type'] = 'application/json'
        payload = json.dumps(payload).encode()
    request = urllib.request.Request(url, data=payload, method=method, headers=headers)
    try:
        with urllib.request.build_opener(NoRedirect).open(request, timeout=timeout) as response:
            return response.read(2_000_000)
    except HTTPError as e:
        raise RuntimeError(f'HTTP {e.code}') from None
    except (TimeoutError, URLError):
        raise RuntimeError('Network failure') from None


def protections():
    require(os.environ.get('GITHUB_REPOSITORY') == 'SundreamSoftware/PoopClicker'
            and os.environ.get('GITHUB_REF') == 'refs/heads/master'
            and os.environ.get('GITHUB_EVENT_NAME') == 'workflow_dispatch', 'release context')
    root = 'https://api.github.com/repos/SundreamSoftware/PoopClicker'
    env = json.loads(fetch(root + '/environments/play-internal'))
    require(any(rule['type'] == 'required_reviewers' and rule.get('reviewers')
                for rule in env['protection_rules']), 'environment reviewers')
    require(env.get('deployment_branch_policy', {}).get('custom_branch_policies'), 'branch restrictions')
    branches = json.loads(fetch(root + '/environments/play-internal/deployment-branch-policies'))
    require(branches['total_count'] == 1 and branches['branch_policies'][0]['name'] == 'master'
            and branches['branch_policies'][0].get('type', 'branch') == 'branch', 'master only')
    require(json.loads(fetch(root + '/git/ref/heads/master'))['object']['sha'] == os.environ['GITHUB_SHA'], 'latest master')


def valid_policy(policy, digest):
    return (len(policy) > 1000 and b'{{' not in policy
            and any(name in policy for name in (b'PoopClicker', b'Poop Clicker'))
            and hashlib.sha256(policy).hexdigest() == digest)


def services():
    data = approved(os.environ)
    policy = fetch(data['PRIVACY_URL'])
    require(valid_policy(policy, os.environ['PRIVACY_SHA256']), 'published privacy policy')
    info = json.loads(fetch(data['BILLING_URL'] + '/health'))
    require(info.get('configured') and info.get('package') == PACKAGE and info.get('version') == 1
            and info.get('app') == hashlib.sha256(data['google_app_id'].encode()).hexdigest(),
            'receipt service')
    require(re.fullmatch(r'[0-9A-Fa-f]{64}', os.environ['UPLOAD_CERT_SHA256']), 'upload certificate')
    require(re.fullmatch(r'projects/[0-9]+/locations/global/workloadIdentityPools/[a-z0-9-]+/providers/[a-z0-9-]+',
                         os.environ['WIF_PROVIDER']), 'WIF provider')
    require(re.fullmatch(r'[a-z0-9-]+@[a-z0-9-]+\.iam\.gserviceaccount\.com',
                         os.environ['PLAY_ACCOUNT']), 'publisher service account')


def play(path, method='GET', payload=None):
    raw = fetch(HOST + path, method, payload, os.environ['ACCESS_TOKEN'], 300)
    return json.loads(raw) if raw else {}


def highest(api, edit, floor):
    codes = [floor]
    for kind in ('apks', 'bundles'):
        for entry in api(edit + '/' + kind).get(kind, []):
            codes.append(int(entry['versionCode']))
    for track in api(edit + '/tracks').get('tracks', []):
        for release in track.get('releases', []):
            codes.extend(int(n) for n in release.get('versionCodes', []))
    return max(codes)


def release(api, floor, code=None, bundle=AAB):
    require(0 < floor < 2100000000, 'last known Play version')
    edit_id = api(EDITS, 'POST', {})['id']
    require(re.fullmatch(r'[A-Za-z0-9._-]+', edit_id), 'edit id')
    edit = EDITS + '/' + edit_id
    committed = False
    try:
        last = highest(api, edit, floor)
        if code is None:
            code = max(100000 + int(os.environ['GITHUB_RUN_NUMBER']), last + 1)
            require(code <= 2100000000, 'version code')
            return code
        require(last < code <= 2100000000, 'newer version required, start a new run')
        raw = bundle.read_bytes()
        result = api('/upload' + edit + '/bundles?uploadType=media', 'POST', raw)
        require(int(result['versionCode']) == code and
                result['sha256'].lower() == hashlib.sha256(raw).hexdigest(), 'uploaded bundle')
        payload = {'track': 'internal', 'releases': [
            {'name': f'Poop Clicker {code}', 'versionCodes': [str(code)], 'status': 'completed'}]}
        track = api(edit + '/tracks/internal', 'PUT', payload)
        require(track['track'] == 'internal' and len(track['releases']) == 1
                and track['releases'][0]['versionCodes'] == [str(code)], 'internal track')
        api(edit + ':validate', 'POST')
        api(edit + ':commit', 'POST')
        committed = True
        if api is play:
            print(f"Google Play internal versionCode {code} committed")
    finally:
        if not committed:
            api(edit, 'DELETE')


if __name__ == '__main__':
    command = sys.argv[1]
    if command == 'protections':
        protections()
    elif command == 'services':
        services()
    elif command == 'version':
        version = release(play, int(os.environ['PLAY_VERSION_FLOOR']))
        with open(os.environ['GITHUB_ENV'], 'a') as f:
            print(f'VERSION_CODE={version}', file=f)
    elif command == 'internal':
        protections()
        release(play, int(os.environ['PLAY_VERSION_FLOOR']), int(os.environ['VERSION_CODE']))
    else:
        sys.exit('Unknown action')
