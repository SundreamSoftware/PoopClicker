# Contributor guide

Work from the repository root. The game root is `godot/`. Use Godot 4.7.2 stable with GDScript. The reference app in `src/`, `public/` and `android/` still builds separately. Keep its browser, React, Node and Capacitor dependencies out of the game's exported runtime.

- Reproduce the issue against the relevant reference function or UI. Where old release notes disagree with an active data definition, record which source and commit you used.
- Keep gameplay in typed domain classes and configuration in resources or JSON. Let Controls render state and submit actions through GameSession. Use signals for results. Reuse shared controls across layouts.
- Keep legacy IDs stable. If a persistence change breaks compatibility, add a version transition and a regression fixture. Verify rejection without mutating a live save, then verify the backup path.
- Keep translation keys in the native CSV catalogs. Supply English and Polish. Verify narrow layouts with long translated content and large balances.
- Extend the suite for the changed domain. Run `tools/godot/test.sh` and the relevant [display tests](TESTING.md). Use the game's test-only save paths. Never replace a developer or player save with a fixture.
- For economy changes, check source formulas, order and flooring. Regenerate comparison fixtures only after identifying the intended difference. Record discrepancies in [ECONOMY.md](ECONOMY.md).
- Keep signing keys, receipts, service files and production credentials out of Git. Disabled services must leave the local game playable. Verify real account and store flows separately.
- Update the checklist and verification report with actual results and open risks. Keep store publication and merges separate from development builds.
