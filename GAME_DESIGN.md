# Poop Clicker game design

## Playing a run

Tap the character to earn Poop Points (PP). Spend PP on generators for continuous income and upgrades for better taps, critical hits, combos and production. Keep tapping to raise the combo. The expression and speed state react to recent taps. Frenzy can extend through sustained play and certain golden catches. Frenzy affects idle income only with the corresponding upgrade.

The player can leave a session and collect capped idle income on return. A reward remains pending until claimed. See [SAVE_SYSTEM.md](SAVE_SYSTEM.md) for what survives restarts, resets and legacy import.

| Resource | Sources | Uses | Survives Flush |
| --- | --- | --- | --- |
| Spendable PP | Taps, idle, offline claims, rewards | 22 generators and 53 run upgrades | No |
| Run PP | Gross PP earned since the last Flush, excluding the starting grant | Prestige calculation | No |
| Lifetime PP | Gross PP earned across runs | Unlocks and achievements | Yes |
| Golden Toilet Paper (GTP) | Events, tasks, streaks, trials, achievements, chests and eligible products | Shop cosmetics, missed decorations, chests, keys, Auto-Buy and Royal Flush | Yes |
| Flush Power | Flush awards | Production multiplier and Royal Flush eligibility | Yes |

The shop offers generator quantities of 1, 10, 25 and the maximum affordable amount. Upgrades buy one level at a time. Auto-Buy costs 2,000 GTP unless already granted. It can buy one generator level or run upgrade at a time, following the selected strategy and enabled categories. Turbo Servo shortens its interval from 15 seconds to 5 seconds over 10 permanent levels.

The first Flush requires 25,000 run PP. Each of the next 24 thresholds doubles. The [campaign rules](CAMPAIGN.md) and [economy](ECONOMY.md) describe later steps and the protection of returning players. The preview uses gross PP earned even if much of it has already been spent. The first Flush of each UTC day adds 25% to the floored power gain before a second floor. Flushing clears run balances, generators, run upgrades, generator milestones, active boosts, the current event, session taps and combo. It retains inventory, GTP, Royal Flush levels, collection, achievements and paid entitlements. Royal Flush has 31 nodes. Eligibility checks include prerequisite levels, Flush count and a minimum amount of permanent Flush Power. The purchase spends GTP. See [ECONOMY.md](ECONOMY.md) for the calculation order.

| Flush count | Milestone |
| ---: | --- |
| 1 | Royal Flush becomes available. |
| 3 | Start with five minutes of **post-reset** production. This can be zero. |
| 5 | Event reward bonus reaches 10%. |
| 10 | Start Plunger Intern at level 5. Unlock King Poop. |
| 15 | Event reward bonus reaches 25%. Unlock Nuclear Poop. |
| 25 | Unlock Diamond Poop. The Royal Throne opens after repairing the preceding room and reaching 25 Flushes. |
| 50 | Permanent production bonus reaches 25%. Unlock Multiverse Poop. |
| 100 | Permanent production bonus reaches 50%. Unlock The Final Poop. Coronation requires the assembled throne and 100 Flushes. |

## Calendar and session play

All calendar boundaries use UTC. Local time zones and daylight saving do not affect dates. The source of a daily challenge is one of 16 templates in three categories. A deterministic FNV-1a hash of day, Flush count and floored PPS seeds Mulberry32. The selection and scaling rules are in [challenge_calendar.gd](godot/core/progression/challenge_calendar.gd) and [progression.json](godot/data/progression.json).

| Activity | Rules and reward |
| --- | --- |
| Daily challenges | 100/200/300 taps for 15 GTP, 300/500/750 PP from taps for 20 GTP and 180/240/300 seconds of play for 25 GTP. The time slot retains 2× tap and 1.5× idle for 10 minutes. One supported reroll per UTC day. |
| Daily Toilet Chest | Claim all three tasks for another 20 GTP (80 total). Completed unclaimed tasks and an eligible chest settle before replacement at rollover. |
| Streak | Days 1–7 pay 2, 5, 10, 15, 20, 25 and 50 GTP, then repeat. Day 3 also grants 2× tap for 15 minutes. Day 7 adds one saver up to two. |
| Missed days | A single missed day consumes an available saver. A longer gap or missing saver resets the day to 1 without advancing the cycle. |
| Bathroom Break | One charge every four hours, up to two plus the paid bonus. Spend a charge on 15 minutes of current PPS or 2× tap for 10 minutes. Excess complete intervals are discarded in one step so repeated claims cannot bypass capacity after a long absence. |
| Session missions | Make 50 taps, land three critical taps and finish an event for 1, 2 and 3 GTP. A new session resets mission progress. The three actions consume 2, 3 and 5 points of the daily 20-point quota. |
| Next goals | Up to three priorities, ordered by available claims, daily tasks, nearby generator milestones, Flush readiness, upcoming worlds, upgrades and prestige milestones. |

### Daily Dump

An attempt consumes the current UTC day at start. Three seconds of countdown precede a 60-second trial. This mode has separate taps, combo and score. There is no PP multiplier in the trial. A tap adds one combo stack up to 30. The combo decays at 1.25 stacks per second. Each tap scores the floor of one point multiplied by `1 + 0.05 × combo`.

| Score | Tier | GTP |
| ---: | --- | ---: |
| 0–59 | None | 0 |
| 60–119 | Bronze | 5 |
| 120–179 | Silver | 10 |
| 180–239 | Gold | 16 |
| 240+ | Diamond | 26 |

Countdown, running and finished states can be restored on the same UTC day. Abandoning consumes the attempt without a payout. The deadline remains anchored to the original countdown. A trial still running in the foreground at midnight can finish normally. Reloading an unfinished attempt from a previous day clears it. Completed unclaimed awards remain available before the next attempt.

A claim records the result once, including lifetime and ISO-week best scores. The weekly grade is a deterministic local estimate based on score and a small week-dependent adjustment. No other players or server rankings are used.

## Events

The executable baseline has **four** active definitions. The historical nine-event list includes retired mechanics. A single event occupies the play area. The scheduler samples delays of 60–240 seconds. Single golden targets also enforce a 180-second cooldown after resolution. Scheduled spawns respect a global one-minute minimum. Golden wins when both deadlines are due. A ten-minute gap guarantees a golden opportunity. The random lane selects uniformly among eligible events, respecting each cooldown. An authorized retry can advance its deadline while retaining the one-minute floor.

| Event | Unlock | Duration | Condition | Base GTP | Base PP |
| --- | --- | ---: | --- | ---: | --- |
| Golden Poop | Start | 4 s | Catch once | 2% for 5 | 40 × tap power |
| Golden Poop Rain | Start | 15 s | Up to 30 individual catches | 2% for 5 per catch | 3 s production per catch |
| Plumber Inspection | 1 Flush | 12 s | Maintain the displayed CPS for at least 55% of the event | 4% for 3 | 45 s production |
| Mega Clog | 3 Flushes | 60 s | Finish 500 taps before expiry | 5% shared bonus pool | 45 s production |

Plumber selects 3–5, 4–6 or 5–7 CPS without immediate repeats. A saved inspection keeps its band. Mega Clog rolls once on victory. The four equally likely results are 3 GTP, one regular key, one regular chest or a stored 15-minute ×2 production boost. Late bosses still grant fragments, without a guaranteed key.

PP retains event upgrades, the highest unlocked milestone bonus and the event perk recorded on spawn. Event GTP is a fixed draw subject to the daily free limit. Up to three rain targets descend in separate full-height lanes in 1.5 s. Empty slots refill until the deadline or spawn cap. Falling leftovers remain catchable until they reach the bottom. Each pickup pays immediately, with no end bonus.

The original scheduler ignores the computed `goldenChanceBonus`. The two Royal Flush nodes that contribute to it retain their prerequisite and stat behavior. Any change to golden spawn odds requires a separate balance decision.

## Playfield access

Covering the field pauses the active field event clock. A return control makes the field accessible again. Production and unrelated clocks continue. A result screen shows the actual event outcome. Rain pickups pay immediately and the receipt includes them in its displayed total.

## Chests and collection

Chest and Flush animations can be skipped. Reduced motion reveals the same receipt immediately. Each of the 59 collection appearances can be visually distinguished with the original IDs and ownership rules. The last two worlds reuse the final base painting with specific lighting and foreground decorations.

The permanent room goal and separate daily indicator lead to the relevant actions. The [room table](CAMPAIGN.md) lists the individual objectives and their rewards. The room map groups them into four chapters. Finished repairs and the strongest unlocked room bonus survive Flush. Players can use any unlocked backdrop.

Campaign chests come from repairs, trophies and completed chapters. Opening one draws a single decoration from up to three unowned candidates. The player can equip it later and buy the missed candidates individually. All six golden motifs change the Flush effect. Aurora also adds a music track. The daily task chest is independent.

### Inventory chests

The shop sells regular, silver and golden chests for 8, 20 and 45 GTP. Matching keys cost 35, 90 and 220 GTP. Campaign and inventory chests share the keys. Each opening requires an empty event slot and consumes one chest and one matching key.

The [reward table](ECONOMY.md#chest-rewards) drives both the preview and the draw for all inventory chests. GTP awards and keys are available immediately. Double Tap, Double Production and time skips are stored until activation. Each cosmetic draw unlocks an unowned item of the rolled rarity or awards one Double Production unit if the pool is complete. These 15 skins, 15 costumes and 15 accessories are exclusive to chests. Players keep pieces bought before the change.

### Collection

Collection → Perks allows a single optional [income profile](ECONOMY.md#skin-perks). Changing appearance never selects a perk. The collection includes 59 gameplay skin IDs sharing 15 P4 materials and 12 worlds sharing 10 backdrops. Material aliases preserve purchases and earned costumes. Equipping the legacy Corny Poop ID matters for its hidden Flush achievement. Selecting a world changes local goals and visuals. Production uses the best unlocked bonus once.

Achievement progress is monotonic. Completion can unlock a costume immediately. The GTP claim is a separate, once-only action. Hidden achievements are revealed upon completion. The collection percentage is the floored mean of skin, world, completed event type, currently owned generator type and achievement fractions. An ordinary Flush can lower that live percentage while achievement progress retains its high-water mark. The final Museum of Swirl achievement can complete once all other achievements and all four other categories are complete. This breaks the original circular requirement without shifting partial thresholds.

## Verification

[ProgressionSuite](godot/tests/progression_suite.gd) compares native behavior with 116 deterministic TypeScript reference cases, including rerolls at multiple production scales, year boundaries, streak cycles, trial scoring and event payouts. Additional tests exercise unlock conditions for all 86 achievements, aliases, every chest outcome per tier, event restoration, clock rollback and claim idempotency.

Regenerate the reference from the preserved TypeScript implementation only when deliberately changing the comparison baseline. Verification leaves the committed data unchanged.

```sh
node --experimental-transform-types scripts/godot-progression-reference.mjs --check
```

The native game and its tests consume committed JSON. The reference generator is a development tool. [PLATFORM_INTEGRATIONS.md](PLATFORM_INTEGRATIONS.md) covers platform-dependent reward availability and verification limits.
