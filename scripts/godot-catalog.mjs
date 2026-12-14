// One-way migration tool only. Run under Node 24 with --experimental-transform-types.
import { registerHooks } from 'node:module'
import { writeFileSync } from 'node:fs'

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

const db = {}
for (const name of ['generators','upgrades','skins','worlds','achievements','challenges',
  'events','royalFlush','flushMilestones','iapProducts','chests','../core/economy/formulas',
  '../core/systems/production','../core/systems/autoBuy','../core/systems/dailyDump',
  '../core/systems/sessionMissions','../core/types/eventRuntime']) {
  const mod = await import('../src/content/' + name + '.ts')
  for (const [k,v] of Object.entries(mod)) {
    if (typeof v !== 'function' && !k.includes('_BY_')) db[k] = v
  }
}
const {resolveP4Material,resolveWorldBackdropPath} = await import('../src/content/assetPaths.ts')
db.MATERIAL_BY_SKIN = Object.fromEntries(db.SKINS.map(s=>[s.id, resolveP4Material(s.id)]))
db.BACKDROPS = Object.fromEntries(db.WORLDS.map(w=>[w.id, 'res:/'+resolveWorldBackdropPath(w.id)]))
const {chestRewardOdds,rollChestReward} = await import('../src/content/chests.ts')
db.CHEST_ROLLS = {}
for (const tier of ['regular','silver','golden']) {
  let total = 0
  db.CHEST_ROLLS[tier] = chestRewardOdds(tier).map(({percent}) => {
    const midpoint = (total + percent / 2) / 100
    total += percent
    return {weight:percent, ...rollChestReward(tier,()=>midpoint)}
  })
}
db.OFFLINE_POLICY = {minimumAwayMs:5000,maximumAwayMs:172800000,maximumCapHours:24}
writeFileSync(new URL('../godot/data/catalog.json',import.meta.url), JSON.stringify(db,null,2)+'\n')
