# Native builds

The Godot project starts at `godot/project.godot`. The top-level `android/`, `src/` and the old release workflows belong to the Capacitor reference. Keep those build trees separate.

## Run locally

Use the standard [Godot 4.7.2 stable editor](https://godotengine.org/download/archive/4.7.2-stable/) and its matching standard export templates. The following commands assume a Linux x86-64 host with Bash and `godot` on PATH. The editor can also open the project directly.

```bash
godot --version
godot --headless --path godot --import
godot --path godot
```

The game uses the Compatibility renderer. Local play needs no Node.js runtime, SDK credentials, test framework, account, Steam client or Android tooling. Import generates compressed textures, translations and the global class index. Run it before executing a script from a clean checkout.

## Test

```bash
tools/godot/test.sh
```

This command uses Git, Python 3 and Godot. It installs the MIT-licensed [GUT 9.7.1](https://github.com/bitwes/Gut/tree/v9.7.1) test add-on from the pinned upstream commit, verifies the revision, imports, checks each first-party GDScript and runs six suites through GUT followed by the UI and presentation runners. The [compatibility table](https://github.com/bitwes/Gut/blob/main/README.md) lists GUT 9.7.1 for Godot 4.7.x. Generated add-ons stay under ignored directories. The game and exports are independent of them. The runner isolates Linux save data and verifies all expected test cases in `artifacts/godot/test/gut.xml`.

The separate CI reference job uses Node 24 and the existing npm lockfile to re-evaluate the original TypeScript formulas, progression and save vectors. It also checks the generated catalog against the committed copy. Native test runs consume the committed data directly. See [TESTING.md](TESTING.md).

## Export

Install the matching templates from the editor or place the contents of the official archive's `templates/` directory in `~/.local/share/godot/export_templates/4.7.2.stable/` on Linux. Override the base directory with `XDG_DATA_HOME` if needed. The desktop script uses standard `file`, `timeout` and `tar` utilities. Run these commands from the repository root.

```bash
tools/godot/export.sh linux windows
tools/godot/export.sh apk aab
```

Select individual targets by name. With zero arguments the script attempts all four in that order. Keep the executable, matching PCK and bundled license notices together. Source notices come from the pinned engine [license](https://github.com/godotengine/godot/blob/4.7.2-stable/LICENSE.txt), [third-party notices](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt) and Nunito OFL.

| Target | Output under `artifacts/godot/` | Verification |
| --- | --- | --- |
| Linux x86-64 | `linux/PoopClicker.x86_64`, PCK, `PoopClicker-linux.tar.gz` | Headless launch with an isolated save |
| Windows x86-64 | `windows/PoopClicker.exe` and PCK | PE32+ header locally and a Windows runner startup check in CI |
| Android debug | `apk/PoopClicker.apk` | Debug signature, 16 KiB ZIP alignment, manifest package, vibration permission and archive integrity |
| Android release | `aab/PoopClicker.aab` | Unsigned archive, manifest, arm64 library and CI bundletool validation including vibration permission |

Exports omit test suites and GUT. The desktop files are standalone local builds without a bundled Steam SDK. See [PLATFORM_INTEGRATIONS.md](PLATFORM_INTEGRATIONS.md) for missing SDK and store checks.

### Android environment

Use JDK 17, Android SDK command-line tools and `unzip`. Set `JAVA_HOME` and `ANDROID_HOME` before first opening the editor. If Godot has cached another location, update the Java and Android SDK paths in Editor Settings under Export → Android.

```bash
sdkmanager "platform-tools" "platforms;android-36" "build-tools;36.1.0"
```

These versions follow the [4.7.2 Android template](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/android/java/app/config.gradle). The stock template uses Android Gradle Plugin 8.6.1 and can warn about compile SDK 36. Both presets use the official Gradle project because the prebuilt APK template produced inconsistent manifest metadata in a packaging test. Godot installs the project into `godot/android/build/` on the first export. Allow disk space and network access for the initial Gradle distribution and dependency downloads. For limited-memory runners, reduce `org.gradle.workers.max` and `org.gradle.jvmargs` in the user's Gradle properties. The packaged ABIs are arm64-v8a, armeabi-v7a and x86_64. Minimum SDK is 24, target SDK is 36.

The application ID remains `pl.sundreamsoftware.poopclicker`. Install QA builds on a clean emulator or test device. A debug signing identity can differ from a previously installed game. Uninstalling an existing game can erase its local data. Export its save from Settings and keep it outside the app before any replacement test.

The debug APK uses Godot's local debug keystore. The unsigned AAB is for inspection. Production requires the original upload identity, a reviewed version code greater than the highest code on every track, signed package verification, an upgrade test with real saves, and device checks. Never commit signing material, editor credentials or service configuration.

## GitHub Actions

[Godot validation and builds](.github/workflows/godot.yml) runs for PRs targeting `master`, pushes to `master` and `feature/godot-migration`, and manual dispatch. The workflow pins action revisions, editor and template SHA-512 digests, GUT and the bundletool SHA-256 digest. The reference job is separate from the native job. Successful native validation enables parallel desktop and Android build jobs, followed by the Windows launch check and an isolated API 35 Android emulator smoke test. CI appends the workflow run number to the project version in a temporary checkout. It uses `100000 + run_number` for the Android QA version code. Rerunning the same workflow run preserves that number.

The workflow only uploads test reports and binaries as Actions artifacts. It has read-only repository permissions and no Play or Steam publisher step. A passing build cannot establish physical device behavior, a service integration, production signing or store eligibility. The original Capacitor publisher and cloud-auth helper have been retired. The independent store-check job compiles the Google libraries without any live IDs, credentials, signing or distribution.

### Internal track

Only the [manual workflow](.github/workflows/google-play-internal.yml) on master uses the protected play-internal environment. Follow [the release guide](PLAY_INTERNAL_PL.md). Run prepare.py only on a disposable checkout. It installs the verified engine template, adds Java sources and scoped backup rules, and modifies the temporary AAB preset, policy and background import settings. AAB signing is external to Godot and happens after bundletool inspection. The upload certificate must match every signed entry. The publisher checks the Play version floor twice, validates the edit and updates only the internal track. No signed bundle is archived in GitHub Actions.

The [Android smoke script](tools/godot/android_smoke.sh) uses a clean hosted Ubuntu runner, KVM, the Android SDK emulator and an API 35 default x86-64 system image. The job starts the launcher alias with ADB, checks touch and Back on an 808 × 1680 display, backgrounds the app, restarts the process and verifies the local JSON digest, taps and session count. It collects screenshots and logs in an Actions artifact. This job only reads data from its own disposable emulator and requires a debug APK.
