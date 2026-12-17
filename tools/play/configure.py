"""Local operator helper. Never accepts secrets as CLI arguments or prints them."""
import argparse
import base64
import getpass
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys
import warnings

from prepare import APP, REWARD, INTER, config, fingerprint, interstitial_config, require

REPO = 'SundreamSoftware/PoopClicker'
ENVIRONMENT = 'play-internal'


def prompt(label):
    value = input(label + ' > ').strip()
    require(value, label)
    return value


def private(label):
    value = getpass.getpass(label + ' (hidden) > ')
    require(value, label)
    return value


def local_file(label):
    path = Path(prompt(label).strip('"')).expanduser().resolve(strict=True)
    root = Path(__file__).resolve().parents[2]
    require(path.is_file() and not path.is_relative_to(root), 'file outside repository')
    return path


def upload(kind, key, value):
    # gh encrypts secrets locally before upload. Pass values on stdin only.
    cmd = ['gh', kind, 'set', key, '--repo', REPO, '--env', ENVIRONMENT]
    if kind == 'variable':
        cmd += ['--body', value]
    result = subprocess.run(cmd, input=value.encode() if kind == 'secret' else None,
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    require(result.returncode == 0, 'GitHub setting ' + key)
    print('Saved', key)


def main(apply, admob_file=None):
    require(sys.stdin.isatty(), 'interactive local terminal')
    warnings.filterwarnings('error', category=getpass.GetPassWarning)
    if admob_file:
        private_fields = interstitial_config(admob_file)
        public = {'ADMOB_PUBLISHER_ID': private_fields[APP].split('~')[0].removeprefix('ca-app-')}
    else:
        public = {'ADMOB_PUBLISHER_ID': prompt('ADMOB_PUBLISHER_ID')}
        private_fields = {}
    public.update({key: prompt(key) for key in ('FIREBASE_PROJECT_ID', 'PRIVACY_URL', 'BILLING_URL')})
    for key in (APP, REWARD, INTER):
        if key not in private_fields:
            private_fields[key] = private(key).strip()
    firebase = local_file('google-services.json')
    encoded = base64.b64encode(firebase.read_bytes()).decode()
    data = config({**public, **private_fields, 'GOOGLE_SERVICES_JSON_BASE64': encoded})
    public['PLAY_CONFIG_SHA256'] = fingerprint(data)
    print('PLAY_CONFIG_SHA256', public['PLAY_CONFIG_SHA256'])
    print('Project', data['project_id'], 'publisher ending', public['ADMOB_PUBLISHER_ID'][-4:])
    print('Firebase Android app ending', data['google_app_id'][-6:])
    print('Rewarded ending', data[REWARD][-4:], 'interstitial ending', data[INTER][-4:])
    if not apply:
        return
    for name in ('WIF_PROVIDER', 'PLAY_ACCOUNT', 'PLAY_VERSION_FLOOR', 'PRIVACY_SHA256', 'UPLOAD_CERT_SHA256'):
        public[name] = prompt(name)
    for name in ('PRIVACY_SHA256', 'UPLOAD_CERT_SHA256'):
        public[name] = public[name].replace(':', '').lower()
        require(re.fullmatch('[a-f0-9]{64}', public[name]), name)
    require(0 < int(public['PLAY_VERSION_FLOOR']) < 2100000000, 'version floor')
    store = local_file('Existing upload keystore')
    secrets = {'PLAY_' + key: value for key, value in private_fields.items()}
    secrets['PLAY_FIREBASE_ANDROID_B64'] = encoded
    secrets['PLAY_UPLOAD_STORE_B64'] = base64.b64encode(store.read_bytes()).decode()
    require(max(map(len, secrets.values())) < 48*1024, 'GitHub secret length')
    for name in ('PLAY_UPLOAD_ALIAS', 'PLAY_UPLOAD_STORE_PASSWORD', 'PLAY_UPLOAD_KEY_PASSWORD'):
        secrets[name] = private(name)
    # Check that this specific key alias matches Play Console before saving anything.
    result = subprocess.run(['keytool', '-exportcert', '-alias', secrets['PLAY_UPLOAD_ALIAS'],
                             '-keystore', str(store), '-storepass:env', 'LOCAL_STORE_PASSWORD'],
                            env={**os.environ, 'LOCAL_STORE_PASSWORD': secrets['PLAY_UPLOAD_STORE_PASSWORD']},
                            capture_output=True)
    require(result.returncode == 0 and hashlib.sha256(result.stdout).hexdigest() == public['UPLOAD_CERT_SHA256'],
            'upload certificate or keystore password')
    print(REPO, ENVIRONMENT, 'will overwrite', len(secrets), 'secrets and', len(public), 'variables.')
    require(prompt('Confirm by typing the environment name') == ENVIRONMENT, 'confirmation')
    for key, value in secrets.items():
        upload('secret', key, value)
    for key, value in public.items():
        if key != 'PLAY_CONFIG_SHA256':
            upload('variable', key, value)
    upload('variable', 'PLAY_CONFIG_SHA256', public['PLAY_CONFIG_SHA256'])


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--apply', action='store_true', help='save settings to the protected GitHub environment')
    parser.add_argument('--admob-config', help='local JSON with publisher, Android app and interstitial IDs')
    args = parser.parse_args()
    try:
        main(args.apply, args.admob_config)
    except (OSError, EOFError, KeyboardInterrupt, getpass.GetPassWarning):
        sys.exit('Local setup stopped. Check input files, terminal, gh and JDK.')
