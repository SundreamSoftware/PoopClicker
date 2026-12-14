// Snapshot the original Settings export after real TypeScript engine actions.
// Node 24 --experimental-transform-types is only needed to regenerate this fixture.
import { registerHooks } from 'node:module'
import { readFileSync, writeFileSync } from 'node:fs'

registerHooks({
  resolve(spec, ctx, next) {
    return next(spec.startsWith('.') && !spec.endsWith('.ts') ? spec + '.ts' : spec, ctx)
  },
  load(url, ctx, next) {
    const mod = next(url, ctx)
    if (url.endsWith('/assetPaths.ts'))
      mod.source = mod.source.toString().replaceAll('import.meta.env.BASE_URL', "'/'")
    return mod
  },
})

const { GameEngine } = await import('../src/core/GameEngine.ts')
const { FixedClock } = await import('../src/core/time/TimeService.ts')
const { serializeSave } = await import('../src/core/save/migrateSave.ts')
const clock = new FixedClock(Date.UTC(2026, 11, 14, 12))
Date.now = () => clock.now()
Math.random = () => 0.9
const game = new GameEngine({ clock, storage: null })
for (let i = 0; i < 120; i++) game.tap()
game.debugGrantPP(50_000)
game.flush()
game.debugGrantPP(10_000)
game.buyGenerator('plunger_intern', 10)
game.buyUpgrade('more_fiber')
game.claimStreak()
game.applyIapGrant('convenience_pack')
game.updateSettings({ haptics: false, reducedMotion: true })
game.startDailyDump()
clock.advance(4_000)
game.tick(4_000)
for (let i = 0; i < 20; i++) game.tapDailyDumpChallenge()
game.spawnEvent('golden_rain')
game.background()
const exported = serializeSave(game.exportSave())
clock.advance(24 * 3_600_000)
game.foreground()
const { awayMs, earned } = game.getSnapshot().offlineReward
const fixture =
  JSON.stringify({ exported, now: clock.now(), awayMs, earned: earned.serialize() }, null, 2) + '\n'
const path = new URL('../godot/tests/save_reference.json', import.meta.url)
if (process.argv.includes('--check')) {
  if (readFileSync(path, 'utf8') !== fixture)
    throw new Error('Legacy Settings export or offline award changed')
} else {
  writeFileSync(path, fixture)
}
