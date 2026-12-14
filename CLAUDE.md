# Poop Clicker development context

Read [AGENTS.md](AGENTS.md) for shared conventions. Review [the migration report](MIGRATION_REPORT.md) for current evidence before changing status.

The runnable scene is `godot/main/main.tscn`. Follow user commands through `GameSession.act`, the economy and progression services, then the persistence boundary. Start UI work in `GameRoot`, `Dashboard`, `PlayField`, `GameDialogs` or the active panel page. Store capabilities are composed by `PlatformService` using `platform/policy.tres`.

Use [BUILD.md](BUILD.md) to import with the matching editor and [TESTING.md](TESTING.md) for local and CI checks. The TypeScript implementation remains a comparison target during this migration. Keep generated .godot data, add-ons installed by the test script, local export templates, signing material and build outputs outside source control.
