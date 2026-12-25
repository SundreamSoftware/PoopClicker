# Poop Clicker

[Konfiguracja Google Play, reklam, zakupów i sekretów](PLAY_INTERNAL_PL.md) · [Device and release checks](docs/RELEASE_CHECKLIST.md)

The native game lives in [godot/](godot/). Open [project.godot](godot/project.godot) in **Godot 4.7.2** and press F5. The same project runs in portrait and desktop layouts. The base game runs offline without Node.js, a store account or an advertising SDK.

```sh
godot --headless --path godot --import
godot --path godot
```

**Before replacing a previous installation**, export a JSON backup in the old Settings screen. In the native game use Settings → Import, check the wallet and collection, and keep the original file. The Android package name is shared. A locally signed debug APK cannot replace a differently signed installation. See [save compatibility](SAVE_SYSTEM.md).

The [renovation campaign](CAMPAIGN.md) includes 11 throne parts. Open the room panel with R or the task counter next to the playfield. Completing two room objectives earns a regular chest. The third earns a trophy.

**Boosts → Chests → Inventory** groups earned and purchased chests by tier. Each matching key opens one chest for a [reward](ECONOMY.md#chest-rewards) of GTP, boosts, time skips, keys or one of 45 exclusive wardrobe items. You can open chests during events. Tap **Skip animation** to see the result immediately.

In **1.3.0**, open Collection → Perks to choose one unlocked bonus or turn it off. Change appearance under Skins without losing the selection. All six profiles have gameplay unlocks. [Economy](ECONOMY.md) lists the new free GTP awards and Flush Power calculation.

The [UX and sound ledger](docs/godot/UX_FIXES.md) covers the preceding playtest. Settings contains the music selector, independent volume controls and reduced motion. The first score is Tiles at Dusk. Still Water is the quieter alternative.

The desktop layout keeps the playfield and active panel side by side with navigation on the left. Narrow windows and phones use a bottom bar. During a visit to Quick Shop the existing recommendations retain their positions. Reopen the panel to start with a fresh ranking.

### Controls

| Input | Action |
| --- | --- |
| Tap or left click on the playfield, Space | Earn PP. During Daily Dump, use its tap button or Space |
| 1 through 6 | Play, Shop, Missions, Awards, Collection, Settings |
| F, Q, B, S, R | Flush, quick shop, boosts, statistics, room objectives |
| Tab, Shift+Tab, Enter | Move focus and activate the focused control within the current dialog |
| Escape or Android Back | Dismiss, confirm abandoning an attempt or return to Play. Choose the offline payout explicitly when a double reward is available |
| F11 | Switch desktop fullscreen |

Desktop builds use a premium policy with direct access to optional reward actions. The Android build exposes store controls only when providers are available. The [migration report](MIGRATION_REPORT.md) lists runtime evidence and outstanding release gates. These are development builds.

[![Desktop game with the production shop](docs/godot/desktop.webp)](docs/godot/desktop.webp)

### Development

| Subject | Reference |
| --- | --- |
| Architecture and code conventions | [Architecture](ARCHITECTURE.md) · [Contributor guidance](AGENTS.md) |
| Rules and data | [Game design](GAME_DESIGN.md) · [Economy](ECONOMY.md) |
| Storage and online services | [Save format](SAVE_SYSTEM.md) · [Platform integrations](PLATFORM_INTEGRATIONS.md) |
| Verification and exports | [Testing](TESTING.md) · [Builds](BUILD.md) |
| Port status | [Checklist](MIGRATION_PLAN.md) · [Report](MIGRATION_REPORT.md) · [Changes](CHANGELOG.md) |

The remainder of this page describes the retained web reference. Its npm commands and historical documents apply to that implementation only.

## Original TypeScript project

Absurd casual / clicker / idle game focused on retention, Flush prestige, collection, and daily engagement.

### Stack

- TypeScript + React 19 + Vite
- Pure TS game engine (`src/core`) + data-driven content (`src/content`)
- Capacitor Android shell (`pl.sundreamsoftware.poopclicker`)
- Vitest, oxlint, Prettier, GitHub Actions CI

### Quick start

```bash
npm install
npm run dev
```

### Android APK

Debug APKs are produced by CI (`PoopClicker-debug` artifact on PR validation) or locally:

```bash
npm run cap:apk
adb install -r android/app/build/outputs/apk/debug/app-debug.apk
```

See [docs/ANDROID.md](docs/ANDROID.md) and [docs/RELEASE.md](docs/RELEASE.md). Binaries are not committed to git.

### Validate

```bash
npm run ci
```

Focused suites:

```bash
npm run validate:content
npm run simulate:economy
```

### Docs

| Doc | Topic |
| --- | ----- |
| [PROGRESSION.md](docs/PROGRESSION.md) | Economy, flush, dailies |
| [TESTING.md](docs/TESTING.md) | Vitest, sim, Android tests |
| [ANDROID.md](docs/ANDROID.md) | APK build & package id |
| [MONETIZATION.md](docs/MONETIZATION.md) | Ads & IAP |
| [EVENTS.md](docs/EVENTS.md) | Live events & UI |
| [ASSETS.md](docs/ASSETS.md) | Manifest & procedural art |
| [ANALYTICS.md](docs/ANALYTICS.md) | Event tracking |
| [RELEASE.md](docs/RELEASE.md) | Ship checklist |

### Assets

Play uses P4 PNG materials + shared face expressions and full-bleed environments
(`public/assets/P4_README.md`). Details: [docs/ASSETS.md](docs/ASSETS.md).
