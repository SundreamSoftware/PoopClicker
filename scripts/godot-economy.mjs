// Test oracle only. The native game and its test runner have no Node dependency.
// Regenerate with Node 24, after npm ci, using --experimental-transform-types.
import { registerHooks } from 'node:module'
import { readFileSync, writeFileSync } from 'node:fs'

registerHooks({
  resolve(s, context, next) {
    return next(s.startsWith('.') && !s.endsWith('.ts') ? s + '.ts' : s, context)
  },
  load(url, context, next) {
    const mod = next(url, context)
    if (url.endsWith('/assetPaths.ts'))
      mod.source = mod.source.toString().replaceAll('import.meta.env.BASE_URL', "'/'")
    return mod
  },
})

const { LargeNumber: Big } = await import('../src/core/numbers/LargeNumber.ts')
const { formatNumber } = await import('../src/core/numbers/formatNumber.ts')
const { geometricCost, geometricSeriesCost, maxAffordableCount } =
  await import('../src/core/economy/formulas.ts')
const { createDefaultSave } = await import('../src/core/save/defaultSave.ts')
const { computeProduction, resolveTapSpeedState } =
  await import('../src/core/systems/production.ts')
const { performFlush } = await import('../src/core/systems/flush.ts')
const { adviseShop, quickShopPicks } = await import('../src/core/systems/shopAdvisor.ts')
const { decideAutoBuy, AUTO_BUY_STRATEGIES } = await import('../src/core/systems/autoBuy.ts')
const { createTestEngine } = await import('../src/core/GameEngine.ts')
const { GENERATORS } = await import('../src/content/generators.ts')
const { UPGRADES, scoreBuildArchetypes } = await import('../src/content/upgrades.ts')
const { ROYAL_FLUSH_NODES } = await import('../src/content/royalFlush.ts')
const { WORLDS } = await import('../src/content/worlds.ts')

const now = Date.parse('2026-09-10T12:00:00Z')
Date.now = () => now
Math.random = () => 0.9
const state = (init) => ({ ...createDefaultSave(now), ...init })
const money = (v) => Big.from(v).serialize()
const record = (obj, keys) => Object.fromEntries(keys.map((k) => [k, obj[k]]))
const cases = {
  now,
  format: [
    0,
    -0.5,
    0.01,
    1.125,
    1.255,
    2.675,
    1125,
    1e24,
    7.25,
    42,
    150.25,
    999,
    1500,
    2500000,
    1e15,
    -3.27e63,
    '9.87e66',
    '2.453e750',
  ].map((v) => [v, formatNumber(Big.from(v))]),
  speed: [0, 0.2, 0.49, 0.5, 1.5, 2, 4.5, 5, 6, 9, 10, 15.5, 16, 16.05, 17].flatMap((cps) =>
    ['idle', 'slow', 'active', 'fast', 'frenzy', 'overdrive'].map((previous) => [
      cps,
      previous,
      resolveTapSpeedState(cps, previous),
    ]),
  ),
  costs: [],
  production: [],
  flush: [],
  purchases: [],
  shop: [],
  taps: [],
  durations: [],
}

for (const def of GENERATORS) {
  const b = Big.from(def.baseCost)
  for (const [level, count] of [
    [0, 1],
    [9, 10],
    [34, 25],
    [5000, 10000],
  ]) {
    const price = geometricSeriesCost(b, def.costGrowth, level, count)
    const funds = price.mul(1.001)
    cases.costs.push([
      def.id,
      level,
      count,
      price.serialize(),
      funds.serialize(),
      maxAffordableCount(funds, b, def.costGrowth, level),
    ])
  }
}
for (const def of UPGRADES) {
  const l = def.maxLevel - 1
  cases.costs.push([
    def.id,
    l,
    1,
    geometricCost(Big.from(def.baseCost), def.costGrowth, l).serialize(),
  ])
}
for (const def of ROYAL_FLUSH_NODES) {
  const l = def.maxLevel - 1
  cases.costs.push([def.id, l, 1, money(Math.floor(def.baseCost * def.costGrowth ** l))])
}

function production(init, combo = 0, frenzyActive = false, tapState = 'idle') {
  const output = computeProduction(state(init), combo, now, { frenzyActive, tapState })
  output.tapPower = output.tapPower.serialize()
  output.pps = output.pps.serialize()
  cases.production.push({ init, combo, frenzyActive, tapState, output })
}
production({})
for (const [i, w] of WORLDS.entries())
  production(
    {
      currentWorldId: w.id,
      flushPower: [0, 1, 499, 500, 501, 502, 600, 1000, 1e4, 1e6, 1e12, 1e16][i],
      generators: { plunger_intern: 25, fiber_farmer: 11 },
      claimedGeneratorMilestones: { plunger_intern: [10, 25], fiber_farmer: [10] },
      purchasedRunUpgrades: {
        more_fiber: 3,
        chili_accelerator: 2,
        reinforced_toilet_seat: 1,
        night_light_loo: 3,
      },
      royalFlushLevels: { rf_gen_1: 4, rf_tap_1: 3 },
      paidProductionMultiplier: (i % 2) + 1,
      paidOfflineCapHours: 4,
      permanentProductionBonus: 0.25,
      activeBoosts: [
        { expiresAt: now, tapMultiplier: 8, idleMultiplier: 8 },
        { expiresAt: now + 1, tapMultiplier: 2, idleMultiplier: 2 },
      ],
    },
    i * 2,
    i % 2 === 0,
    'fast',
  )
production(
  {
    generators: Object.fromEntries(GENERATORS.map((g) => [g.id, 1000])),
    claimedGeneratorMilestones: Object.fromEntries(
      GENERATORS.map((g) => [g.id, g.milestones.map((m) => m.level)]),
    ),
    purchasedRunUpgrades: Object.fromEntries(UPGRADES.map((u) => [u.id, u.maxLevel])),
    royalFlushLevels: Object.fromEntries(ROYAL_FLUSH_NODES.map((n) => [n.id, n.maxLevel])),
    flushPower: 5000,
    permanentProductionBonus: 0.5,
    currentWorldId: 'omni_throne',
  },
  28,
  true,
  'overdrive',
)
for (const [count, pp, day] of [
  [0, 24999, null],
  [0, 25000, null],
  [0, 35000, null],
  [2, 1e6, '2026-09-10'],
  [4, 1e7, '2026-09-11'],
  [9, 1e12, null],
  [14, 1e12, null],
  [24, 1e15, null],
  [49, 1e21, null],
  [99, 1e30, null],
]) {
  const init = {
    flushCount: count,
    runPPEarned: money(pp),
    flushPower: count * 21,
    firstFlushOfDayClaimedDate: day,
    generators: { plunger_intern: 100 },
    purchasedRunUpgrades: { more_fiber: 5 },
    royalFlushLevels: { rf_gen_1: 2 },
    gtp: 300,
    currentPP: money(120),
    lifetimePPEarned: money(pp),
    activeBoosts: [{ expiresAt: now + 100, tapMultiplier: 2, idleMultiplier: 2 }],
  }
  const { ok, save, preview } = performFlush(state(init), now)
  cases.flush.push({
    init,
    ok,
    preview: record(preview, [
      'flushPowerGain',
      'newFlushPower',
      'newGlobalMultiplier',
      'firstFlushBonusApplied',
    ]),
    output: record(save, [
      'flushCount',
      'currentPP',
      'runPPEarned',
      'lifetimePPEarned',
      'generators',
      'purchasedRunUpgrades',
      'royalFlushLevels',
      'gtp',
      'permanentProductionBonus',
      'ownedSkins',
      'unlockedWorlds',
    ]),
  })
}
for (const [id, index, balance] of [
  ['plunger_intern', 0, 14],
  ['plunger_intern', 0, 15],
  ['plunger_intern', 1, 1000],
  ['plunger_intern', 2, 1e5],
  ['fiber_farmer', 3, 1e10],
  ['premium_fiber', 0, 1000],
  ['more_fiber', 0, 50],
  ['rf_tap_1', 0, 0],
  ['rf_tap_2', 0, 0],
]) {
  const init = {
    currentPP: money(balance),
    runPPEarned: money(balance),
    lifetimePPEarned: money(balance),
    buyMultiplierIndex: index,
    gtp: 100,
    flushCount: 1,
    flushPower: 25,
  }
  const engine = createTestEngine(init, now)
  const { ok } = GENERATORS.some((g) => g.id === id)
    ? engine.buyGenerator(id)
    : id.startsWith('rf_')
      ? engine.buyRoyalFlush(id)
      : engine.buyUpgrade(id)
  cases.purchases.push({
    id,
    init,
    ok,
    output: record(engine.exportSave(), [
      'currentPP',
      'runPPEarned',
      'gtp',
      'generators',
      'claimedGeneratorMilestones',
      'purchasedRunUpgrades',
      'royalFlushLevels',
    ]),
  })
}
for (const strategy of AUTO_BUY_STRATEGIES) {
  const init = {
    autoBuyStrategy: strategy,
    autoBuyUnlocked: true,
    autoBuyEnabled: true,
    currentPP: money(1e9),
    generators: { plunger_intern: 8, fiber_farmer: 4 },
    purchasedRunUpgrades: { more_fiber: 5, eternal_combo: 2 },
  }
  cases.shop.push({
    init,
    pick: decideAutoBuy(state(init)),
    advice: adviseShop(state(init)),
    quick: quickShopPicks(state(init)),
    build: scoreBuildArchetypes(init.purchasedRunUpgrades),
  })
}
for (const crit of [false, true]) {
  const init = {
    tapCount: 4,
    purchasedRunUpgrades: { more_fiber: 3, chili_accelerator: 2, chain_reaction_seat: 8 },
  }
  const engine = createTestEngine(init, now)
  Math.random = () => (crit ? 0 : 0.9)
  const result = engine.tap()
  Math.random = () => 0.9
  cases.taps.push({ init, output: { ...result, gained: result.gained.serialize() } })
}
for (const hours of [1, 24, 7 * 24, 30 * 24]) {
  const init = {
    generators: { fiber_farmer: 8, plunger_intern: 9 },
    purchasedRunUpgrades: { night_light_loo: 2 },
    flushPower: 15,
  }
  const engine = createTestEngine(init, now)
  engine.tick(hours * 3600000)
  cases.durations.push({ hours, init, pp: engine.exportSave().currentPP })
}
const target = new URL('../godot/tests/economy_reference.json', import.meta.url)
const json = JSON.stringify(cases, null, 2) + '\n'
if (process.argv.includes('--check')) {
  if (readFileSync(target, 'utf8') !== json) throw new Error('Legacy economy vectors changed')
} else writeFileSync(target, json)
console.log(
  'Reference vectors',
  Object.values(cases)
    .filter(Array.isArray)
    .reduce((n, a) => n + a.length, 0),
)
