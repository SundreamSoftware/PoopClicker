# Offline store demo

Build only through Store demo APK in a disposable checkout. The installer modifies the checkout. Never use that checkout for release. Production and locked builds receive no demo code.

- Verified locally with Godot 4.8 headless on base 0946ca6. Shop → TEST · 14 opens all 14 entries including legacy convenience_pack. All 14 grants, repeat currency purchase and duplicate durable rejection passed. Catalog USD prices are examples. Progression gates are deliberately bypassed.
- Android check pending. Install the separate .storedemo APK, verify rewards after restart and clear its app data to reset. No actual payments or Play restore. Do not import demo saves into the regular game.
- Google Play permissions require a separate Cloud Shell run of bash tools/play/diagnose-refunds.sh.

The APK artifact is named PoopClicker-store-demo and retained for seven days.
