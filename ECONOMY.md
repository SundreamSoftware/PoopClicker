# Native economy

## Campaign · R01–R05 through F100

[EraEconomy](godot/core/economy/era_economy.gd) applies a [separate price book](godot/data/balance/era_economy.json) to a copy of the 1.4 catalog for saves with an `era` record. The archived oracle, identifiers and GTP prices stay unchanged. The rules below this section describe the earlier game. See [measurements and replay commands](docs/ERA_BALANCE.md) for the campaign.

- Flush uses gross PP earned in this attempt. Goals interpolate geometrically between the specified anchors, from 800 PP for F1 to 2e18 PP for F100. Purchases leave the progress bar intact. Each chapter multiplies PP goals and PP prices by another 9.5. The cumulative factors in R02 through R05 are 9.5, 90.25, 857.375 and 8,145.0625. In R05 the first Flush requires 6,516,050 PP and the last one requires 1.6290125e22 PP.
- Each eligible Flush grants exactly 1 FP and clears this attempt's PP and generators. Only Floods also clear PP upgrades within a chapter. Each chapter has Floods at F20, F45, F70 and F91. Prestige at F100 in each of the first four chapters starts the next chapter with zero FP, generators and PP upgrades. It restarts the room track, retains the collection and grants GP. The player can continue shopping at R05 F100. This is the last available room.
- Both channels share `(1 + 0.02 × FP) × 1.5^Floods × 10^(chapter − 1)`. The old hidden pace, first-run adjustment, legacy world factor and daily FP bonus are disabled. Permanent milestone bonuses and lifetime GP remain separate. Tile and turbine effects count at most 15 rooms in the current chapter.
- Timed production and tap multipliers apply independently. The 1–5% dividend uses generator production before timed boosts, then receives the timed tap factor once. Critical, splash and inventory Double Tap still exclude that dividend. Inventory Double Production still doubles only generator income.
- Generator and upgrade PP costs use their respective geometric growth rates. The 25 chapter generators use 1.15. The Rocket Engineer becomes available at R02 F91. In R03 the Orbital Mechanic, Lunar Miner, Martian Agronomist, Cryogenic Pump and Kuiper Probe unlock at F0, F20, F45, F70 and F91 respectively. R04 opens the Photon Drive, Symbiotic Filter, Harbor Tug, Stellar Power Plant and Galactic Relay at the same thresholds. R05 adds the Radio Telescope, Pulsar Dynamo, Tidal Turbine, Plasma Rotor and Gravity Collector at the same thresholds. Prices and goals through R04 F100 are unchanged from `49a29715`. The final base generator at F92 and PP upgrades at F92 and F95 are now available in each chapter. Shop guidance and Auto-Buy rank decimal gains divided by decimal costs even above 1e308.
- On a fresh campaign the 125th lifetime Flush raises offline efficiency from 50% to 60% before other bonuses. The 150th grants 100 GTP outside the daily limit and an extra slot. The 175th unlocks a tap effect. The 200th awards 150 GTP and the Void Poop costume, the 225th grants a title and the 250th awards 250 GTP and a frame. The saved legacy FP rank leaves the campaign award at 1 FP. These one-time rewards follow lifetime progress, which can differ on migrated saves.

## Economy 1.4.0

This section supersedes the reference balance below. Base comparison commit `34b2d726` includes the Android store bridge. [Expansion](godot/core/economy/expansion.gd) applies [versioned tuning](godot/data/balance/expansion.json) to a private copy of the generated catalog. Regeneration remains deterministic. Existing store IDs, room IDs and generator IDs are stable.

### Income and gates

- Critical chance caps at 25%, chain probability at 35% and additional critical hits at two. For critical multiplier M and k extra hits, use `1 + (1 + k) × (M − 1)`. The cap for M increases from 6 to 17 between Flush 25 and 100. Force a first critical by manual tap 20. The PPS dividend is 1–5% per tap, added after splash and critical effects. Soften the combined tap bonus above +500% with exponent 0.8.
- Tune the run using piecewise linear interpolation between the production anchors. The first run gets ×1.45. This additional adjustment controls duration independently of the visible FP reward. The FP multiplier alone increases less than the proposed 4–6% per run in the late game.
- For run number n, start at 25,000 PP, double through 25, multiply by 1.35 through 100, by 1.06 through 250, then by 1.03. Cap the final exponent input at 60 billion to stay in the decimal domain. Preserve one ongoing v4 late round, then apply the new curve. FP retains the logarithmic taper above 100×. The first-ever reset adds ×1.5 before flooring, alongside the first UTC daily ×1.25. FP production grows by 0.05 per point to 500, then 0.035 to 2,000, then by `3.13 × (sqrt(FP) − sqrt(2000))` above that threshold.
- Every reset restores a Plunger Intern and Fiber Farmer. Starting funds never count toward the next gate. Upgrades start at 1, Daily Dump and the second room at 2, slow pickup at 3, contracts at 5, team at 7, Royal and album at 10. The scheduled boss begins at 15 and repeats every ten resets. Four base contracts and the second helper slot unlock at 20.
- A breakthrough at F ≥ 100 grants `floor(5 × (F/100)^1.5 × (1 + 0.1 × harvest rank))` GP. Lifetime GP contributes +2% each even after spending. Four branches have five ranks each. A branch unlocks a generator. All 15 [toilets](CAMPAIGN.md) open during the first cycle. Eligibility uses the higher of the live and best Flush counts. Room goals only affect optional rewards and visuals. See [save rules](SAVE_SYSTEM.md) for what persists.
- Base offline efficiency is 50%. Royal adds 5 points per rank through 75%. Late milestones and the active collector add to this, capped at 100%. Premium or an active paid season gives 100%. Time cap stays 8–24 hours. An existing quote survives a rules change.

### Currency and offers

Converted free awards use 80% in the first seven days of a new save, then 65%, rounded per grant with positive minimum one. Fixed journey payouts use their listed amounts. Recurring free grants share a 150 GTP UTC-day budget. Achievements, season tiers, milestones, paid credits, inventory chests and key exchanges use separate accounting. The 40 new achievements total 640 GTP at the mature rate or 800 at the introductory rate.

The 37 Royal nodes cost 41,926 GTP in total. The largest costs 3,966. Prices use `floor(base × 1.35^rank)`. A respec refunds current catalog prices and costs 0 once per cycle, then 50 GTP. Auto-Buy costs 800 GTP for generators and a further 1,500 for upgrades and a queue. Old earned automation and restored Convenience Pack receive tier II. No product grants GP.

Contract slots rotate in eight-hour UTC blocks. Events use 14-day blocks and seasons 30-day blocks from the Unix epoch. Unspent event tokens expire at rollover. The 30-tier pass covers the current season only. Product configuration, first-pack doubling, license tests and disclosure requirements are in [the Play guide](PLAY_INTERNAL_PL.md). The inventory allows six Double Tap activations, six Double Production activations and three instant production claims per UTC day. Each has a separate counter. Advertising limits apply to grants. Each rewarded placement grants one item up to five times per UTC day with its own 60-second cooldown. Choose 15 minutes of Double Tap, 15 minutes of Double Production, a 15-minute skip or a regular chest. Interstitials are limited to three impressions per session, on confirmation starting with the first Flush.

### Retention audit of c8b3ca0

The Flush panel displays current and next pace separately from FP. The wallet splits the total journey factor into pace and remaining bonuses for display. Production still multiplies the original journey factor once. The run index is completed Flushes plus one. Run 40 has pace ×1.42, run 100 ×34 and run 1000 ×2200. The journal and Flush preview share checkpoints, including existing goals at 8, 30, 35, 40, 45, 50, 60 and 75. These add no grants.

Godot 4.7.2, 10-second steps, full combo, expected critical and splash values, no ads, GTP or random events. Times are cumulative active h:mm:ss. The first nine CSV columns matched the base for all 100 active runs.

| Mode | Manual taps/s | F1 | F10 | F25 | F50 | F100 |
|---|---:|---:|---:|---:|---:|---:|
| active | 4 | 0:06:00 | 1:15:20 | 5:04:30 | 16:48:30 | 39:32:00 |
| active | 2 | 0:07:30 | 1:25:20 | 5:29:10 | 18:24:50 | 43:53:50 |
| advisor | 4 | 0:06:10 | 1:15:50 | 5:07:30 | 16:59:00 | 40:20:10 |
| campaign | 4 | 0:06:00 | 1:06:50 | 4:12:10 | 11:23:30 | 24:03:10 |
| advisor_rooms | 4 | 0:06:10 | 1:08:00 | 4:14:40 | 11:28:50 | 24:31:40 |

The advisor modes spend the same upgrade budget and prioritize the best affordable generator from ShopAdvisor.auto_pick before the usual bulk purchases. This isolates one choice without simulating the entire Auto-Buy scheduler. These historical campaign measurements use the old thresholds before the change from master 06a3f3d. The current simulator includes every room at its new gate. The combined profile is close to the audit’s 24.4 h estimate. The isolated generator choice alone does not reproduce that speedup. The audit’s random critical sequence and purchasing code were unavailable.

At four taps/s, runs 51–100 took 20:20 to 36:00, median 26:30. Sixteen exceeded 30 minutes. Given the room sensitivity, the curve is unchanged pending human playtests. Three six-minute sessions eight hours apart reached F10/F25/F100 after 2.33/8.33/56.00 elapsed days. The zero-input profile reached F9 during a 2,000 h horizon.

The late plateau follows from the intended cap. Four manual plus three automatic taps at a 5% PPS dividend produce 0.35 PPS on top of passive production. The dividend fraction approaches 0.35/1.35 = 25.926%. At two manual taps/s this falls to 20%. The added direct tap column falls from 0.002972% at F50 to under 0.000001% at F100 in the base profile. Critical and splash bonuses still apply to that direct component. Both new CSV columns are percentages of all PP earned during the run, including offline income.

### Reproducing the comparison

Use Godot 4.7.2 and initialize the project with `godot --headless --path godot --import`. Run `godot --headless --path godot --script tests/econ_sim2.gd -- active 250 10`. Arguments are mode, target Flush, shopping interval in seconds, session length in seconds wall-time horizon in hours and optional manual taps per second (1–4, default 4). For example, use "active 100 10 360 2000 2" or "advisor_rooms 100 10". Use the historical simulator from the corresponding checkout for pre-1.4 comparisons.

| Profile | Result |
|---|---|
| Active, base → branch | F1 8m40s → 6m, F10 1h14m10s → 1h15m20s, F25 4h11m10s → 5h04m30s, F50 9h14m20s → 16h48m30s, F100 18h26m30s → 39h32m |
| Active after 100 | F250 101h06m30s. Median run 23m30s, 122 of 150 runs in the 20–30 minute band. |
| Tap share | F100 99.999% → 25.926%. Maximum through F50 25.966%. Peak expected critical factor through F25 2.482 and from F100 6.890. |
| `checkin 100 10 120 4000`, 360 or 600 s | Three sessions daily. F100 after approximately 109, 56 or 42 days respectively. |
| `zero 100` | After F1 collect offline every eight hours and reset when eligible. Over 2,000 hours the base stopped at F1, this branch reached F9. |
| `campaign 100` | F100 in 24h03m10s with all possible standard room bonuses given immediately at the gate. This is a sensitivity test without repair time. |
| `premium 100` | 30h44m50s, 22.2% faster than the active control. The proposal targeted 15–20%. |
| `cycle2 100`, `cycle3 100` | 19h23m and 18h17m40s with copper, 50% permanent production, 5 or 10 lifetime GP and preset pipe choices. About 49% and 46% of the active control. |

The deterministic player uses four taps per second, full combo, expected critical and splash returns, shopping every ten seconds and no GTP, events, ad grants, contracts or manual room advances. It estimates the effect of selected shop and progression inputs. Actual use of rooms, helpers and events can change time materially. These times are single runs and cannot measure player retention. The base measurements differ from the planning document because the shopping strategy and base revision are explicit here.

## Historical reference through 1.3

The rules and hardware measurements below describe the earlier build. Use the section above for the active balance.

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

## Native field rewards

[Live event rules](GAME_DESIGN.md) and [native tuning](godot/data/balance/gold.json) replace the TypeScript event reward vectors and the tiers used in 2f4ebb8. Each success or rain catch rolls once. Event GTP uses the fixed face amount with the standard daily ceiling, without multiplying or applying the free-credit ratio. At 30 catches the expected uncapped rain credit is 3 GTP and base PP is 90 seconds of production. Rain receipts are informational only. The other three base PP amounts are 40 times tap power, 45 seconds for inspection and 45 seconds for the boss. The production rate is taken before idle skin perks.

## Daily and purchase amounts

Daily tasks grant 15 + 20 + 25 GTP and a 20 GTP completion chest. The repeating seven-day login schedule grants 127 GTP per week, so completing both earns 687 GTP per week. Neither consumes the shared 150 GTP budget. Event caps and milestone payouts are unchanged. Existing daily targets survive until UTC rollover. No duplicate grants for claimed tasks.

The [new pack catalog](godot/data/balance/gtp_packs.json) defines the planned Polish prices in grosz. Play remains the sole source of checkout prices. Each pack size earns a one-time bonus of ceil(15% of base), shared across versions of the same SKU. The first totals are 35, 92, 207, 437 and 920 GTP. Legacy receipts keep the original base and bonus for refunds.

## Free GTP

[The credit policy](godot/data/balance/gtp.json) applies to eligible scaled credits. Calculate the original positive integer amount after bonus multiplication, flooring and any quota, then pay `max(1, roundi(0.65 × amount))`. A zero stays zero. At an exact half, round up. The examples 5 → 3, 10 → 7 and 40 → 26 illustrate why a player's aggregate change can differ from 35%.

Eligible credits include achievements, session missions and Daily Dump. All 86 achievement credits total 3,287 GTP, previously 5,035. The daily mission budget is still 20 raw points. Two complete sets of 2, 3 and 5 points pay 12 GTP in all. Existing balances, key exchanges, purchases and valid previously quoted trial prizes keep their full amounts. Keys, purchasable skins, Royal upgrades and Auto-Buy keep their prices.

## Skin perks

[The profile table](godot/data/balance/skin_perks.json) maps 59 skin IDs. The default look and Toilet Tycoon have no bonus. All profiles have a free path. Equipping a material, costume or accessory automatically applies its earned bonus. Each slot adds percentage points independently. Wood, Pirate and the Coffee mug give 7.5% tap, 1.5% idle and 4% event PP before upgrades. Moving coffee, the watch and the two pins to accessories preserves their original IDs, prices and requirements. Event rewards use the three sources captured at spawn. Free material appearances can still be worn without the underlying bonus. Players who obtained an appearance first can now unlock its original GTP material once at the catalog price.

| Profile ID | PP source and factor |
| --- | --- |
| tap | Manual taps ×1.05 |
| idle | Active generator production ×1.03 |
| offline | Capped offline award ×1.04 |
| event | Successful event PP including each rain catch ×1.04 |
| hybrid | Manual taps ×1.025 and active generators ×1.015 |
| shift | Active generators ×1.015 and offline ×1.02 |

Derive tap-from-PPS and reward minutes before applying these factors. Active production affects the shop preview and the actual tick. A manual tap bonus precedes splash and critical effects. Starter PP, stored minutes, bathroom breaks, trial scores, FP formulas and GTP have no direct perk multiplier. The event profile is fixed at spawn. The offline award is fixed on return.

## Purchases and prestige

For base price B, current level L, growth r and count n, the first price is B × rᴸ. A batch costs that price multiplied by (rⁿ−1)/(r−1), or n when growth is effectively one. Production purchases support 1, 10, 25 and MAX. Exponential search followed by binary search bounds MAX at 10,000 levels per transaction. Run upgrades buy one level. Only the spendable counter decreases.

Auto-Buy costs 800 GTP or comes with the Convenience Pack. Turbo Servo reduces the interval from 15 to 5 seconds. The advisor uses a five-taps-per-second estimate, excludes unaffordable candidates for automatic purchases, respects category preferences, and uses the original lane priorities. Balanced and Smart share the reference ranking. The native version fixes the reference MAX selection overriding an explicit single Auto-Buy purchase. Automatic purchases never buy permanent upgrades.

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

The reset clears run PP, generators and milestones, run upgrades, combo, run-specific boosts, the active event and session taps. Active timed inventory boosts keep their deadlines. Retained progression includes lifetime earnings, permanent unlocks, room repairs, GTP and inventory. Start bonuses use post-reset production, including the starter generator from Flush ten. A bonus increases wallet and lifetime PP only. The new run starts at zero earned PP so the bonus cannot immediately trigger another reset. The campaign checks room eligibility separately. Royal nodes check prerequisite nodes, Flush count and the base FP threshold, then spend only `floor(baseCost × growth^level)` GTP.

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

### Manual upgrade quantities (menu v5)

The single-level quote still uses the original Big multiplication. For n > 1 the
manual quote and debit share ShopRules.series over baseCost, costGrowth and
the current level. No generator discount applies. The requested count is capped
at maxLevel. MAX uses a bounded search against the actual quote. A shortfall
rejects the entire upgrade order. Quick shop and automatic purchases retain their
single-level calls. The upgrade selector is local to the panel, independent of
the saved generator quantity. No save schema or tuning changes.

### Boost inventory
The Godot store at commit 4f88c60 sold a combined multiplier. The production and tap offers now each use the existing `boostPrices` and `boostMinutes` arrays (20, 50 and 100 GTP for 15, 30 and 60 minutes). A purchase adds one unit to `journey.stock`. Only a successful activation consumes the unit and increments its daily counter. Purchases, ad grants and uses are counted separately.

- Double Tap doubles the manual part of a tap, including splash and critical effects. Add the normal generator dividend once. It works before the first generator and leaves automatic taps and event rewards unchanged.
- Double Production requires positive PPS. Apply it to the live generator rate after computing base awards and dividends. Display the adjusted rate and production factor. Offline rewards include only the active part of the capped absence. Instant production, events, previously banked chest payouts and starting grants retain their ordinary rates.
- Both timers can run at once. A second unit of the same kind stays in inventory. Legacy pairs, including previously earned ad rewards, and season coupons each supply a tap unit and a production unit. Using one leaves the other available, including after reload. Already active global bonuses retain their shared expiration. A Starter Pack arriving during either new effect preserves its remaining time until the pack ends or is refunded.

### Chest rewards

The [reward table](godot/data/balance/chest_drops.json) uses the revised GTP schedule from PR #34. It replaces the first three GTP rows of the prototype at `a8e233a` and keeps the remaining rows and cosmetic pools. The archived nine outcomes in `CHEST_ROLLS` at `642ef47` are only used for compatibility. Reward chests cost 8/20/45 GTP and the matching keys cost 35/90/220 GTP. The shop sells them independently. All chests of the same tier use that table, including [room milestones](CAMPAIGN.md#vault), purchases and other grants.

Each opening spends one chest and one matching key for one row. The draw uses 10,000 equally likely integer positions per tier. GTP awards are final and exempt from the free credit conversion and daily cap. Multipliers and time skips go into inventory for later activation.

The mean includes all openings and counts non-currency rewards as zero GTP. The percentage uses the full shop price of a chest plus its key. In all three tiers, the top three GTP payouts exceed that price and account for 17% of openings.

| Tier | Chest and key | Mean direct GTP | Mean share of price |
|---|---:|---:|---:|
| Regular | 43 | 21.70 | 50.47% |
| Silver | 110 | 54.55 | 49.59% |
| Golden | 265 | 131.80 | 49.74% |

| Reward | Regular | Silver | Golden |
|---|---:|---:|---:|
| GTP | 18 (20%) | 45 (20%) | 110 (20%) |
| GTP | 30 (25%) | 75 (25%) | 180 (25%) |
| GTP | 45 (12%) | 115 (12%) | 280 (12%) |
| GTP | 80 (4%) | 200 (4%) | 480 (4%) |
| GTP jackpot | 200 (1%) | 500 (1%) | 1,200 (1%) |
| Double Tap | 2 × 15 min (8%) | 2 × 30 min (6%) | 3 × 60 min (3%) |
| Double Production | 2 × 15 min (8%) | 2 × 30 min (5%) | 3 × 60 min (3%) |
| Time skip | 2 × 15 min (8%) | 2 × 30 min (5%) | 3 × 60 min (2%) |
| Matching key | 1 regular (5%) | 1 silver (5%) | 1 golden (5%) |
| Extra key reward | 1 silver (1%) | 1 golden (1%) | 2 golden (1%) |
| Common cosmetic | 6% | 4% | 0% |
| Rare cosmetic | 1.8% | 8% | 6% |
| Epic cosmetic | 0.2% | 3.5% | 13% |
| Legendary cosmetic | 0% | 0.5% | 5% |

The 45 chest-exclusive cosmetics include 15 skins, 15 costumes and 15 accessories. The common, rare, epic and legendary pools contain 24, 12, 6 and 3 items respectively. Each missing item in the rolled pool has an equal chance. Completing a pool converts its row to one Double Production unit for 15/30/60 minutes, keeping that row's probability. Cosmic Lord, Abyssal Lord and Phoenix retain their separate acquisition rules.

Opening a chest leaves the player's appearance and equipment unchanged. Room decorations are unavailable as rewards or purchases. The 20 GTP bonus for completing daily tasks remains separate and requires no key.

Version 5 saves keep all earlier purchases in `wardrobePurchases`, including items that have become chest-exclusive. The same list records new cosmetic drops. Previously banked PP and idle boost minutes remain claimable. Saved reward previews use `journey.previewVersion` to identify the row order. Loading an older pending preview restores the daily reroll allowance and preserves both the unopened chest and key.

### Short skips and rewarded stock
Existing skip IDs 0–2 retain their durations. Slots 3 and 4 pay 900 and 1800 seconds of the same PP reward rate for 25 and 50 GTP. Activation counters reset at the UTC day boundary. A completed boost ad grants only the selected 15-minute item. Five Double Tap ads and five Double Production ads provide at most 75 minutes of each bonus per UTC day. Neither reduces the five skip or five regular chest claims. A chest ad grants no key. The legacy immediate ×2 action counts against both boost quotas. Ad-free accounts use the existing free-claim policy. A newly credited Starter Pack or Mega Bundle includes one of each plus one 30-minute skip. Restoring entitlements does not replay consumables.

## GTP refund debt

The native game debits the entire credited grant on revocation, including the first-pack bonus. This replaces the balance cap in PurchaseService._revoke at 98cc3b4. The signed balance is the net wallet. A 50 GTP refund at 27 leaves −23. Earning 10 then buying 50 leaves 37. Ordinary GTP purchases require sufficient funds. Reset discards a positive balance and preserves debt. Already revoked receipts remain final and are never charged again.

### Standard Collection cosmetics
For cosmetics available in the shop, the individual GTP prices in common through mythic order are 25/75/180/360/650 for skins, 35/100/240/480 for costumes and 15/40/90/180 for accessories. The last two categories reserve mythics for bundles. Exceptions take precedence over rarity. Phoenix requires a completed seven-day streak. Abyssal Lord costs 1000 GTP for all three pieces. Cosmic Lord is a durable Play product (PLN 59.99 target) with four cosmetics, 200 GTP, two of each 30-minute boost, two golden keys and two golden chests. Consumables are granted only on initial verified credit.
