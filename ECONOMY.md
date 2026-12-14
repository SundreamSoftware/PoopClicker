# Native economy

The post-migration display fix restores exact integers that lost a unit when the normalized mantissa was converted to a label. The formatter checks the integer round trip before flooring. Purchases, fractional floors, reward probabilities, multipliers and production rates retain their prior calculations. The 150 ms gain display window only groups labels.

The reference is the executable TypeScript at `bdfac90`. The old progression notes describe several earlier balancing passes. The native project reads the original identifiers, levels, unlocks, production rates, growth curves, thresholds and rewards from [the catalog](godot/data/catalog.json). The additional constants formerly embedded in functions live in [interaction.json](godot/data/balance/interaction.json). Regenerating the catalog overwrites direct edits to that file.

## Numeric domain

PP counters and rates use [Big](godot/core/economy/big.gd). A value is a signed binary64 mantissa times ten to an integer exponent. Saves use `{m,e}`. Nonzero magnitudes have a mantissa in [1,10). Addition ignores an operand when the exponents differ by 15 or more, matching the original precision policy. Purchases compare decimal values before subtracting. Invalid numeric inputs are rejected at the save boundary. Non-finite inputs to Big and division by zero return zero.

The source has no finite end-of-game PP maximum. The highest initial generator price is 10²⁴ PP and the final generator grows by 1.25 per level. Buying 10,000 levels at level 5,000 costs approximately 1.78754 × 10¹⁴⁷⁸ PP. This exceeds a binary64 number's range. The native exponent saturates at ±1,000,000,000, with underflow to zero. `num()` is a bounded projection for metrics and challenge progress. Prefer decimal arithmetic for the actual balances.

GTP uses integers. Flush Power remains a binary64 value, matching JavaScript's integer precision through 2⁵³. Extremely large gains use exponentiation before conversion, with total FP limited to 10²⁴⁰. This keeps room for multiplier arithmetic and avoids the old overflow case that silently awarded zero FP. Display multipliers represent boost stacks up to about 10³². Additional boosts remain in the PP calculations. Advisor estimates saturate their PP inputs at 10²⁷⁰. These bounds matter for artificial or extreme saves. Presentation uses the reference suffixes K to Vg, then scientific notation, with a decimal comma in Polish.

## Active income

[IncomeModel](godot/core/economy/income_model.gd) collects additive effects in order from run upgrades, Royal nodes and claimed achievement bonuses. The same calculation supplies previews and the multiplier breakdown.

- Flush multiplier is 1 + 0.05 × min(FP,500) + 0.025 × max(0,FP−500).
- Global production multiplies the Flush factor, world factor, permanent milestones, paid legacy multiplier, global effects and unexpired idle boosts in that order. The new Convenience Pack provides no production multiplier.
- A generator contributes base production × level × generator effects × claimed milestones × idle effects × global production. Milestones at 10, 25, 50, 100, 250, 500 and 1,000 multiply cumulatively. Best-generator amplification is added before Frenzy and combo effects.
- A tap uses the combo before increment. The tap factor multiplies additive tap upgrades, tap boosts, Flush, world, permanent and paid factors, global effects and the claimed milestone bonus. Multiply by 1 + 0.05 × combo, then add the configured share of PPS.
- With splash enabled, the fifth lifetime tap and each fifth tap thereafter adds another tap worth 1 + splash power times the normal tap. Crit applies afterward. The base chance is 2%, capped at 75%. The base multiplier is 5. Chains can multiply the award up to three more times.
- The CPS window covers the last second. Each tap and each fixed 100 ms sample updates the rolling average with 30% weight on the new sample. The visual state uses instant CPS with hysteresis. Frenzy starts at 10 rolling CPS before upgrades and lasts eight seconds plus applicable bonuses. Its idle effect requires an upgrade.

[Economy](godot/core/economy/economy.gd) advances by elapsed milliseconds. Active time splits at boost expiry, Frenzy expiry and Auto-Buy decisions. Combo production integrates only the portion above its threshold. This removes frame-dependent award boundaries. Background income uses the separate [offline policy](SAVE_SYSTEM.md).

## Purchases and prestige

For base price B, current level L, growth r and count n, the first price is B × rᴸ. A batch costs that price multiplied by (rⁿ−1)/(r−1), or n when growth is effectively one. Production purchases support 1, 10, 25 and MAX. Exponential search followed by binary search bounds MAX at 10,000 levels per transaction. Run upgrades buy one level. Only the spendable counter decreases.

Auto-Buy costs 2,000 GTP or comes with the Convenience Pack. Turbo Servo reduces the interval from 15 to 5 seconds. The advisor uses a five-taps-per-second estimate, excludes unaffordable candidates for automatic purchases, respects category preferences, and uses the original lane priorities. Balanced and Smart share the reference ranking. The native version fixes the reference MAX selection overriding an explicit single Auto-Buy purchase. Automatic purchases never buy permanent upgrades.

Flush becomes available at 25,000 run PP. The gain is `max(1, floor(floor(10 × (runPP / 25000)^0.33) × dailyFactor))` for eligible runs. The first Flush of the UTC day uses 1.25, otherwise 1. A previously claimed future day blocks the bonus. The reset clears run PP, generators and milestones, run upgrades, combo, temporary boosts, active event and session taps. Retained progression includes lifetime earnings, permanent unlocks, GTP and inventory. Start bonuses use the post-reset production, including the starter generator from Flush ten. Royal nodes check prerequisite nodes, Flush count and the base FP threshold, then spend only `floor(baseCost × growth^level)` GTP.

## Reproduction and evidence

Run the following from the repository root. Node 24 and the original dependencies are only needed to independently regenerate or verify the oracle.

```sh
npm ci
node --experimental-transform-types scripts/godot-economy.mjs --check
tools/godot/test.sh
godot --headless --path godot --script tests/profile_economy.gd
```

[The oracle generator](scripts/godot-economy.mjs) executes the original engine and functions using a fixed UTC clock. [EconomySuite](godot/tests/economy_suite.gd) replays the committed inputs. The 323 reference cases cover 172 price and MAX vectors, 90 CPS transitions, 18 formatting cases, 14 production profiles, 10 prestige states, 9 purchases, 4 advisor strategies, 2 forced tap paths and 4 durations. Numeric comparisons use a 10⁻¹⁰ relative tolerance for nonzero PP. Additional regressions cover 500 rapid taps, preview invalidation, 1,100 simultaneous boosts and the same 20-second active session at 1, 15, 30, 60 and 120 simulated FPS. The isolated suite passed 1,282 checks.

The duration vectors advance active production analytically with nine Intern levels, eight Fiber Farmer levels, two Night Light Loo levels and 15 FP. They do not model user behavior or wall-clock soak testing.

| Active duration | TypeScript and Godot PP, rounded |
| --- | ---: |
| 1 hour | 67,284 |
| 24 hours | 1,614,816 |
| 7 days | 11,303,712 |
| 30 days | 48,444,480 |

Measured on headless Godot 4.7.2, Linux x86-64, AMD EPYC 9V45. The early profile uses two generators and one upgrade. The late profile uses all 22 generators at level 500, all 53 run upgrades at level one and 100 Flushes. Each row measures only the domain call. Rendering, input routing, persistent storage, services and device battery use are outside this microbenchmark.

| Operation | Samples per profile | Early p50 / p95 (µs) | Late p50 / p95 (µs) |
| --- | ---: | ---: | ---: |
| Compute production | 2,000 | 58 / 95 | 347 / 406 |
| Tap | 2,000 | 71 / 109 | 362 / 451 |
| Advance 100 ms | 2,000 | 70 / 85 | 362 / 576 |
| Shop advice, unchanged levels | 100 | 1,327 / 1,603 | 5,095 / 5,231 |
| Shop advice, changed generator level | 100 | 1,638 / 1,813 | 8,299 / 10,765 |

The initial late-game advisor took 32,077 µs median for unchanged levels. Reusing the baseline generator projections and skipping idle recalculation for tap-only effects reduced the median to 5,095 µs. Advice should be refreshed on relevant changes.
