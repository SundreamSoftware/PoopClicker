# Native economy

The executable TypeScript at `bdfac90` remains the reference for generator prices, tap math, boosts and legacy rewards. The [campaign](CAMPAIGN.md) changes the Flush requirement, room progression, event payouts and chest acquisition. These changes supersede the corresponding legacy catalog entries. [The catalog](godot/data/catalog.json) keeps original identifiers for imported saves. Regenerating it overwrites direct edits. Input thresholds and advisor constants live in [interaction.json](godot/data/balance/interaction.json).

The formatter checks the integer round trip before flooring so normalized mantissas preserve exact integer labels. The 150 ms gain display window only groups labels.

## Numeric domain

PP counters and rates use [Big](godot/core/economy/big.gd). A value is a signed binary64 mantissa times ten to an integer exponent. Saves use `{m,e}`. Nonzero magnitudes have a mantissa in [1,10). Addition ignores an operand when the exponents differ by 15 or more, matching the original precision policy. Purchases compare decimal values before subtracting. Invalid numeric inputs are rejected at the save boundary. Non-finite inputs to Big and division by zero return zero.

The source has no finite end-of-game PP maximum. The highest initial generator price is 10²⁴ PP and the final generator grows by 1.25 per level. Buying 10,000 levels at level 5,000 costs approximately 1.78754 × 10¹⁴⁷⁸ PP. This exceeds a binary64 number's range. The native exponent saturates at ±1,000,000,000, with underflow to zero. `num()` is a bounded projection for metrics and challenge progress. Prefer decimal arithmetic for the actual balances.

GTP uses integers. Flush Power remains a binary64 value, matching JavaScript's integer precision through 2⁵³. Extreme ratios use the logarithm of their decimal components, with total FP limited to 10²⁴⁰. This keeps room for multiplier arithmetic and avoids the old overflow case that silently awarded zero FP. Display multipliers represent boost stacks up to about 10³². Additional boosts remain in the PP calculations. Advisor estimates saturate their PP inputs at 10²⁷⁰. These bounds matter for artificial or extreme saves. Presentation uses the reference suffixes K to Vg, then scientific notation, with a decimal comma in Polish.

## Active income

[IncomeModel](godot/core/economy/income_model.gd) collects additive effects in order from run upgrades, Royal nodes and claimed achievement bonuses. The same calculation supplies previews and the multiplier breakdown.

- Flush multiplier is 1 + 0.05 × min(FP,500) + 0.025 × max(0,FP−500).
- Global production multiplies the Flush factor, world factor, permanent milestones, paid legacy multiplier, global effects and unexpired idle boosts in that order. The world factor is one plus the highest unlocked room bonus. Returning to an earlier room keeps that factor. Multiple rooms never stack. The Convenience Pack provides no production multiplier.
- A generator contributes base production × level × generator effects × claimed milestones × idle effects × global production. Milestones at 10, 25, 50, 100, 250, 500 and 1,000 multiply cumulatively. Best-generator amplification is added before Frenzy and combo effects.
- A tap uses the combo before increment. The tap factor multiplies additive tap upgrades, tap boosts, Flush, world, permanent and paid factors, global effects and the claimed milestone bonus. Multiply by 1 + 0.05 × combo, then add the configured share of PPS.
- With splash enabled, the fifth lifetime tap and each fifth tap thereafter adds another tap worth 1 + splash power times the normal tap. Crit applies afterward. The base chance is 2%, capped at 75%. The base multiplier is 5. Chains can multiply the award up to three more times.
- The CPS window covers the last second. Each tap and each fixed 100 ms sample updates the rolling average with 30% weight on the new sample. The visual state uses instant CPS with hysteresis. Frenzy starts at 10 rolling CPS before upgrades and lasts eight seconds plus applicable bonuses. Its idle effect requires an upgrade.

[Economy](godot/core/economy/economy.gd) advances by elapsed milliseconds. Active time splits at boost expiry, Frenzy expiry and Auto-Buy decisions. Combo production integrates only the portion above its threshold. This removes frame-dependent award boundaries. Background income uses the separate [offline policy](SAVE_SYSTEM.md).

## Free GTP

[The credit policy](godot/data/balance/gtp.json) applies once to each free credit. Calculate the original positive integer amount after bonus multiplication, flooring and any quota, then pay `max(1, roundi(0.65 × amount))`. A zero stays zero. At an exact half, round up. The examples 5 → 3, 10 → 7 and 40 → 26 illustrate why a player's aggregate change can differ from 35%.

This includes achievements, daily tasks and chests, streaks, missions, live events, Daily Dump and historical chest rolls. All 86 achievement credits total 3,287 GTP, previously 5,035. The daily mission budget is still 20 raw points. Two complete sets of 2, 3 and 5 points pay 12 GTP in all. Existing balances, key exchanges, purchases and valid previously quoted trial prizes keep their full amounts. Keys, skins, Royal upgrades and Auto-Buy keep their prices.

## Skin perks

[The profile table](godot/data/balance/skin_perks.json) maps 59 skin IDs. The default look and Toilet Tycoon have no bonus. All profiles have a free path. One selection can be enabled or cleared independently of the visible costume. Duplicate effects do not stack.

| Profile ID | PP source and factor |
| --- | --- |
| tap | Manual taps ×1.05 |
| idle | Active generator production ×1.03 |
| offline | Capped offline award ×1.04 |
| event | Successful final event PP ×1.04 |
| hybrid | Manual taps ×1.025 and active generators ×1.015 |
| shift | Active generators ×1.015 and offline ×1.02 |

Derive tap-from-PPS and reward minutes before applying these factors. Active production affects the shop preview and the actual tick. A manual tap bonus precedes splash and critical effects. Rain pickups, starter PP, stored minutes, bathroom breaks, trial scores, FP formulas and GTP have no direct perk multiplier. The event profile is fixed at spawn. The offline award is fixed on return.

## Purchases and prestige

For base price B, current level L, growth r and count n, the first price is B × rᴸ. A batch costs that price multiplied by (rⁿ−1)/(r−1), or n when growth is effectively one. Production purchases support 1, 10, 25 and MAX. Exponential search followed by binary search bounds MAX at 10,000 levels per transaction. Run upgrades buy one level. Only the spendable counter decreases.

Auto-Buy costs 2,000 GTP or comes with the Convenience Pack. Turbo Servo reduces the interval from 15 to 5 seconds. The advisor uses a five-taps-per-second estimate, excludes unaffordable candidates for automatic purchases, respects category preferences, and uses the original lane priorities. Balanced and Smart share the reference ranking. The native version fixes the reference MAX selection overriding an explicit single Auto-Buy purchase. Automatic purchases never buy permanent upgrades.

### Flush requirement

[Prestige](godot/core/economy/prestige.gd) provides the same threshold for eligibility, FP, goal hints and progress displays. Let `n = flushCount − legacyFlushCount` be the number of completed campaign Flushes. Fresh games start with both counters at zero. For pre-v4 saves the offset is the imported Flush count. The current run keeps its earned PP and original threshold, even if the player already has hundreds of Flushes. Milestones and room gates still use the lifetime count.

The [curve](godot/data/balance/flush_curve.json) has bounded exponential stages and a linear tail. Each stage continues from the previous requirement.

| Next campaign Flush | Required PP |
| --- | --- |
| 1 through 25 | 25,000 × 2ⁿ |
| 26 through 100 | Requirement at 25 × 1.35^(n − 24) |
| 101 through 250 | Requirement at 100 × 1.02^(n − 99) |
| 251 onward | Requirement at 250 × (1 + 0.02 × (n − 249)) |

The first three requirements are 25,000, 50,000 and 100,000 PP. Flush 10 needs 12,800,000 PP and Flush 25 needs 419,430,400,000 PP. The later stages are tuning parameters. The original proposal covered the first ten only.

Let `R = runPP / requiredPP`. Through R = 100, use `f(R) = R^0.33`. Above 100 use `f(R) = 100^0.33 × (1 + 0.33 × ln(R / 100))`. The two expressions agree in value and slope at the transition. Earned FP is unchanged on load. For an eligible run, the new gain is `max(1, floor(floor(10 × f(R)) × dailyFactor))` subject to the numeric cap above. The first Flush of the UTC day uses 1.25, otherwise 1. A previously claimed future day blocks the bonus. Meeting the requirement exactly grants 12 FP with the daily bonus and 10 otherwise.

The reset clears run PP, generators and milestones, run upgrades, combo, temporary boosts, active event and session taps. Retained progression includes lifetime earnings, permanent unlocks, room repairs, GTP and inventory. Start bonuses use post-reset production, including the starter generator from Flush ten. A bonus increases wallet and lifetime PP only. The new run starts at zero earned PP so the bonus cannot immediately trigger another reset. The campaign checks room eligibility separately. Royal nodes check prerequisite nodes, Flush count and the base FP threshold, then spend only `floor(baseCost × growth^level)` GTP.

## Reproduction and evidence

Run the following from the repository root. Node 24 and the original dependencies are only needed to independently regenerate or verify the oracle.

```sh
npm ci
node --experimental-transform-types scripts/godot-economy.mjs --check
tools/godot/test.sh
godot --headless --path godot --script tests/profile_economy.gd
```

[The oracle generator](scripts/godot-economy.mjs) executes the original engine and functions using a fixed UTC clock. [EconomySuite](godot/tests/economy_suite.gd) replays the committed inputs. The 323 reference cases cover 172 price and MAX vectors, 90 CPS transitions, 18 formatting cases, 14 production profiles, 10 prestige states, 9 purchases, 4 advisor strategies, 2 forced tap paths and 4 durations. Numeric comparisons use a 10⁻¹⁰ relative tolerance for nonzero PP. Additional regressions cover 500 rapid taps, preview invalidation, 1,100 simultaneous boosts and the same 20-second active session at 1, 15, 30, 60 and 120 simulated FPS. On Godot 4.7.2 the economy suite passed 3,332 assertions. Six of ten historical prestige vectors exceed the new knee. The test independently calculates their expected gains, post-Flush multipliers and dependent starting grants. The remaining four use the original gains. The TypeScript reference and fixtures are unchanged. Campaign cases compare equal progress ratios and check that starting grants leave run earnings empty. The [curve suite](godot/tests/flush_curve.gd) passed 2,077 additional checks, including stage boundaries, reloads and consecutive resets. See [campaign measurements](CAMPAIGN.md#reproducible-simulations) for the scripted playthroughs.

The duration vectors advance active production analytically with nine Intern levels, eight Fiber Farmer levels, two Night Light Loo levels and 15 FP. They do not model user behavior or wall-clock soak testing.

| Active duration | TypeScript and Godot PP, rounded |
| --- | ---: |
| 1 hour | 67,284 |
| 24 hours | 1,614,816 |
| 7 days | 11,303,712 |
| 30 days | 48,444,480 |

Historical pre-campaign measurements on headless Godot 4.7.2, Linux x86-64, AMD EPYC 9V45. The early profile uses two generators and one upgrade. The late profile uses all 22 generators at level 500, all 53 run upgrades at level one and 100 Flushes. Each row measures only the domain call. Rendering, input routing, persistent storage, services and device battery use are outside this microbenchmark.

| Operation | Samples per profile | Early p50 / p95 (µs) | Late p50 / p95 (µs) |
| --- | ---: | ---: | ---: |
| Compute production | 2,000 | 58 / 95 | 347 / 406 |
| Tap | 2,000 | 71 / 109 | 362 / 451 |
| Advance 100 ms | 2,000 | 70 / 85 | 362 / 576 |
| Shop advice, unchanged levels | 100 | 1,327 / 1,603 | 5,095 / 5,231 |
| Shop advice, changed generator level | 100 | 1,638 / 1,813 | 8,299 / 10,765 |

The initial late-game advisor took 32,077 µs median for unchanged levels. Reusing the baseline generator projections and skipping idle recalculation for tap-only effects reduced the median to 5,095 µs. Advice should be refreshed on relevant changes.
