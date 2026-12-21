import base64
import hashlib
import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase
from unittest.mock import patch, Mock

from prepare import APP, REWARD, INTER, PACKAGE, admob, approved, config, fingerprint, interstitial_config, admob_test_config
from publish import release, protections, valid_policy


class ReleaseGuards(TestCase):
    def setUp(self):
        # Ephemeral non-routable fixture. Never passed to stage, an SDK or a network client.
        publisher = 'pub-' + str(int.from_bytes(os.urandom(8)) % 10**16).zfill(16)
        prefix = 'ca-app-' + publisher
        project = 'offline-fixture'
        firebase = {'project_info': {'project_id': project, 'project_number': '123456789'},
                    'client': [{'client_info': {'android_client_info': {'package_name': PACKAGE},
                                'mobilesdk_app_id': '1:123456789:android:' + 'f'*16},
                                'api_key': [{'current_key': 'AIza' + 'x'*35}]}]}
        self.env = {'ADMOB_PUBLISHER_ID': publisher, APP: prefix+'~1234567890',
                    REWARD: prefix+'/1001001001', INTER: prefix+'/1001001002',
                    'PRIVACY_URL': 'https://sundreamsoftware.pl/privacy',
                    'BILLING_URL': 'https://offline-fixture.run.app', 'FIREBASE_PROJECT_ID': project,
                    'GOOGLE_SERVICES_JSON_BASE64': base64.b64encode(json.dumps(firebase).encode()).decode()}
        self.env['PLAY_CONFIG_SHA256'] = fingerprint(config(self.env))

    def test_policy_brand_and_digest(self):
        for name in (b'PoopClicker', b'Poop Clicker'):
            page = name + b' ' * 1100
            digest = hashlib.sha256(page).hexdigest()
            self.assertTrue(valid_policy(page, digest))
            self.assertFalse(valid_policy(page + b'!', digest))
        for page in (b'PoopClicker', b'Other' + b' ' * 1100, b'PoopClicker {{' + b' ' * 1100):
            self.assertFalse(valid_policy(page, hashlib.sha256(page).hexdigest()))

    def test_required_and_pinned(self):
        self.assertTrue(approved(self.env))
        for k in self.env:
            with self.subTest(k=k):
                self.assertRaises(ValueError, approved, {**self.env, k: ''})
        self.assertRaises(ValueError, approved, {**self.env, INTER: self.env[REWARD], REWARD: self.env[INTER]})

    def test_mismatch_and_sample(self):
        for k, v in [('ADMOB_PUBLISHER_ID', 'pub-3940256099942544'), ('FIREBASE_PROJECT_ID', 'other-project'),
                     ('PRIVACY_URL', 'http://sundreamsoftware.pl/privacy'), ('BILLING_URL', 'https://other.invalid'),
                     ('GOOGLE_SERVICES_JSON_BASE64', 'bad'), (REWARD, self.env[INTER])]:
            self.assertRaises(ValueError, config, {**self.env, k: v})

    def test_interstitial_config_is_isolated_from_release(self):
        partial = {key: self.env[key] for key in ('ADMOB_PUBLISHER_ID', APP, INTER)}
        with TemporaryDirectory() as work:
            path = Path(work) / 'admob.json'
            path.write_text(json.dumps(partial))
            self.assertEqual(interstitial_config(path), {key: partial[key] for key in (APP, INTER)})
            path.write_text(json.dumps(self.env))
            self.assertRaises(ValueError, interstitial_config, path)
        self.assertRaises(ValueError, config, partial)
        self.assertRaises(ValueError, approved, {**self.env, REWARD: ''})
        self.assertRaises(ValueError, interstitial_config, __file__)

    def test_sample_ads_are_isolated_from_release(self):
        with patch.dict(os.environ, self.env):
            sample = admob_test_config()
        self.assertEqual(sample, {
            APP: 'ca-app-pub-3940256099942544~3347511713',
            INTER: 'ca-app-pub-3940256099942544/1033173712',
            REWARD: 'ca-app-pub-3940256099942544/5224354917',
        })
        self.assertRaises(ValueError, config, {**self.env, **sample})

    def test_interstitial_owner_and_format(self):
        for key, bad in [(APP, self.env[INTER]), (INTER, self.env[APP]),
                         (INTER, 'ca-app-pub-3940256099942544/1033173712'), (INTER, ''),
                         ('ADMOB_PUBLISHER_ID', 'pub-3940256099942544')]:
            with self.subTest(key=key):
                self.assertRaises(ValueError, admob, {**self.env, key: bad}, interstitial_only=True)

    def test_branch_gate(self):
        with patch.dict(os.environ, GITHUB_REF='refs/heads/not-master'):
            self.assertRaises(ValueError, protections)

    def api(self, path, method='GET', payload=None):
        self.paths.append((path, method))
        if path.endswith('/edits'):
            return {'id': '123'}
        if path.endswith('/bundles'):
            return {'bundles': [{'versionCode': 1201}]}
        if path.endswith('/tracks'):
            return {'tracks': [{'track': 'production', 'releases': [{'versionCodes': ['200001']}]}]}
        if path.endswith('uploadType=media'):
            return {'versionCode': 200002, 'sha256': hashlib.sha256(payload).hexdigest()}
        if method == 'PUT':
            self.assertTrue(path.endswith('/tracks/internal'))
            self.assertEqual(payload['track'], 'internal')
            return payload
        return {}

    def test_upward_only_and_rollback(self):
        self.paths = []
        with patch.dict(os.environ, GITHUB_RUN_NUMBER='1'):
            self.assertEqual(release(self.api, 9), 200002)
            self.assertEqual(release(self.api, 300000), 300001)
        self.assertRaises(ValueError, release, self.api, 9, 200001)
        self.assertEqual(self.paths[-1][1], 'DELETE')
        self.assertFalse(any('uploadType' in path for path, _ in self.paths))
        bundle = Mock(spec=Path)
        bundle.read_bytes.return_value = b'fixture'
        self.assertRaises(ValueError, release, self.api, 9, 200003, bundle)
        self.assertEqual(self.paths[-1][1], 'DELETE')
        self.assertFalse(any(method == 'PUT' for _, method in self.paths))
        release(self.api, 9, 200002, bundle)
        self.assertTrue(self.paths[-2][0].endswith(':validate'))
        self.assertTrue(self.paths[-1][0].endswith(':commit'))

    def test_operator_helper_keeps_secrets_off_command_line(self):
        from configure import upload
        with patch('configure.subprocess.run') as cli, patch('builtins.print'):
            cli.return_value.returncode = 0
            upload('secret', 'PLAY_UPLOAD_KEY_PASSWORD', 'temporary-test-value')
            self.assertNotIn('temporary-test-value', str(cli.call_args.args))
            self.assertEqual(cli.call_args.kwargs['input'], b'temporary-test-value')
            self.assertIn('play-internal', cli.call_args.args[0])

    def test_policy_requires_confirmed_fields_and_escapes_text(self):
        from privacy import render
        template = Path(__file__).with_name('privacy.html').read_text()
        fields = dict(CONTROLLER='A & B', EMAIL='qa@invalid.invalid', DATE='2026-12-15',
                      DETAILS_PL='Test', DETAILS_EN='Test')
        self.assertRaises(ValueError, render, template, {})
        page = render(template, fields)
        self.assertIn(b'A &amp; B', page)
        self.assertNotIn(b'{{', page)
