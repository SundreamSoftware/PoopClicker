// Test fixture generator only. Run with Node 24 --experimental-transform-types.
import { registerHooks } from 'node:module'
import { readFileSync, writeFileSync } from 'node:fs'

registerHooks({
  resolve(spec, ctx, next) {
    return next(spec.startsWith('.') && !spec.endsWith('.ts') ? spec + '.ts' : spec, ctx)
  },
})

const { createDefaultSave } = await import('../src/core/save/defaultSave.ts')
const { generateDailyChallenges, processStreak } = await import('../src/core/systems/daily.ts')
const { LargeNumber } = await import('../src/core/numbers/LargeNumber.ts')
const { estimateWeeklyLeagueStanding } = await import('../src/core/systems/weeklyLeague.ts')
const { utcWeekKey, startDailyDumpRuntime, tickDailyDump, tapDailyDump } =
  await import('../src/core/systems/dailyDump.ts')
const { computeProduction } = await import('../src/core/systems/production.ts')
const { computeEventRewards } = await import('../src/core/systems/eventSystem.ts')
const { EVENTS } = await import('../src/content/events.ts')

const challenges = []
const weekly = []
const dump = []
const streak = []
const rewards = []
const start = Date.UTC(2026, 11, 14, 12)
const day = 86_400_000

for (const date of ['2026-01-01', '2026-08-08', '2026-12-14', '2027-01-01', '2027-01-04', '2029-12-31']) {
  const now = Date.parse(date + 'T12:00Z')
  for (const pps of [0, 20, 1e15, 1e24]) {
    const save = createDefaultSave(now)
    const profile = pps === 20
      ? {flushCount: 6, highestCPS: 8.5, generators: {plunger_intern: 140}, purchasedRunUpgrades: {lucky_seat: 10, rhythm_plumbing: 5}}
      : {}
    Object.assign(save, profile)
    const tasks = generateDailyChallenges(save, now, LargeNumber.from(pps))
    const rerolled = generateDailyChallenges(save, now, LargeNumber.from(pps), tasks.map(t => t.templateId))
    challenges.push({
      now, pps, profile, tasks: tasks.map(t => [t.templateId, t.target]),
      rerolled: rerolled.map(t => t.templateId),
    })
  }
  for (const score of [0, 100, 400, 900, 2000]) {
    const { weekKey, percentile, tier } = estimateWeeklyLeagueStanding(score, utcWeekKey(now))
    weekly.push({ now, score, weekKey, percentile, tier })
  }
}

for (const gap of [0, 1000, 600, 400, 300, 150]) {
  let trial = startDailyDumpRuntime(start)
  const first = trial.countdownEndsAt
  trial = tickDailyDump(trial, first, 0)
  if (gap) {
    for (let t = first; t < trial.endsAt; t += gap) {
      trial = tickDailyDump(trial, t, t === first ? 0 : gap)
      trial = tapDailyDump(trial, t)
    }
  }
  const { rewardTier, gtpReward, score, peakCombo } = tickDailyDump(trial, trial.endsAt)
  dump.push({ gap, rewardTier, gtpReward, score, peakCombo })
}

let save = createDefaultSave(start)
for (let i = 0; i < 40; ++i) {
  const now = start + i * day
  ;({ save } = processStreak(save, now))
  streak.push([save.dailyStreak, save.dailyStreakCycle, save.streakSaverCharges, save.gtp])
}

for (const flushCount of [3, 5, 15, 100]) {
  const state = {
    ...createDefaultSave(start), flushCount, generators: { plunger_intern: 10 },
    royalFlushLevels: { rf_event_1: 2 },
  }
  const prod = computeProduction(state, 0, start)
  for (const event of EVENTS) {
    const { pp, gtp } = computeEventRewards(event.id, state, prod)
    rewards.push({ id: event.id, flushCount, pp: pp.toNumber(), gtp })
  }
}

const output = new URL('../godot/tests/progression_reference.json', import.meta.url)
const json = JSON.stringify({ start, challenges, weekly, dump, streak, rewards }, null, 2) + '\n'
if (process.argv.includes('--check')) {
  if (readFileSync(output, 'utf8') !== json) {
    throw new Error('TypeScript progression results differ from the committed Godot reference')
  }
} else {
  writeFileSync(output, json)
}
