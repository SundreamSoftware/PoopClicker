# Poop Clicker game design

## Playing a run

Tap the character to earn Poop Points (PP). Spend PP on generators for continuous income and upgrades for better taps, critical hits, combos and production. Keep tapping to raise the combo. The expression and speed state react to recent taps. Frenzy can extend through sustained play and certain golden catches. Frenzy affects idle income only with the corresponding upgrade.

The player can leave a session and collect capped idle income on return. A reward remains pending until claimed. See [SAVE_SYSTEM.md](SAVE_SYSTEM.md) for what survives restarts, resets and legacy import.

| Resource | Sources | Uses | Survives Flush |
| --- | --- | --- | --- |
| Spendable PP | Taps, idle, offline claims, rewards | 22 generators and 53 run upgrades | No |
| Run PP | Gross PP earned since the last Flush, excluding the starting grant | Prestige calculation | No |
| Lifetime PP | Gross PP earned across runs | Unlocks and achievements | Yes |
| Golden Toilet Paper (GTP) | Events, tasks, streaks, trials, achievements, chests and eligible products | Skins, declined cosmetics, keys, Auto-Buy and Royal Flush | Yes |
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
| Daily challenges | Activity, economy and event slots pay 5, 7 and 12 GTP. The event slot adds 2× tap and 1.5× idle for 10 minutes. A supported reward grant can replace one unfinished challenge per UTC day. A delayed grant must still match the active day and unfinished task. |
| Daily Toilet Chest | Claim all three tasks to earn the converted value of 40 + 5 per streak cycle. Completed but unclaimed tasks and an eligible chest settle before replacement at rollover. |
| Streak | Days 1–7 start at 5, 8, 0, 12, 0, 20 and 50 GTP, floored after a 15% increase per additional cycle up to cycle 5. Day 3 grants 2× tap for 15 minutes. Day 5 adds 15 after scaling. Apply the [free GTP conversion](ECONOMY.md#free-gtp) once to the total. Day 7 adds one saver up to two. |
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
| Golden Poop | Start | 4 s | Catch the target on its uninterrupted descent | 5 | 3 min PPS |
| Golden Poop Shower | Start | 15 s | Catch 1, 5, 12 or 20 of up to 30 targets | Up to 15 | Up to 2 min PPS |
| Plumber Inspection | 1 Flush | 12 s | Maintain 4–6 rolling CPS for at least 55% of the event | 12 | 4 min PPS |
| Mega Clog | 3 Flushes | 25 s | Make 120 taps across three phases | 20 | 10 min PPS |

Event rewards multiply by `1 + event reward upgrades + highest unlocked event milestone bonus`. Floor the resulting GTP and then apply the free GTP conversion. With no upgrades the four full payouts are 3, 10, 8 and 13 GTP. Each shower catch separately grants 40 times pre-perk tap power. Up to three targets can be live at once. Empty slots refill until the deadline or spawn cap. Falling leftovers remain catchable until they pass the lower boundary. Rain awards 25%, 50%, 75% or 100% of the final bonus at the four thresholds. The single golden target exits through the bottom of the field at expiry. Its gaze tracking and facial reactions respect reduced motion. The native save keeps positions and birth times, preserving remaining trajectories after a restart.

The original scheduler ignores the computed `goldenChanceBonus`. The two Royal Flush nodes that contribute to it retain their prerequisite and stat behavior. Any change to golden spawn odds requires a separate balance decision.

## Playfield access

Covering the field pauses the active field event clock. A return control makes the field accessible again. Production and unrelated clocks continue. A result screen shows the actual event outcome. Rain pickups pay immediately and the receipt includes them in its displayed total.

## Chests and collection

Chest and Flush animations can be skipped. Reduced motion reveals the same receipt immediately. Each of the 59 collection appearances can be visually distinguished with the original IDs and ownership rules. The last two worlds reuse the final base painting with specific lighting and foreground decorations.

The permanent room goal and separate daily indicator lead to the relevant actions. The [room table](CAMPAIGN.md) lists the individual objectives and their rewards. The room map groups them into four chapters. Finished repairs and the strongest unlocked room bonus survive Flush. Players can use any unlocked backdrop.

Campaign chests come from repairs, trophies and completed chapters. Each offers up to three unowned cosmetics. A player can keep the choice open across sessions, equip or hide the result and buy previously declined options. All six golden motifs change the Flush effect. Aurora also adds a music track. The daily task chest is independent.

### Previously purchased chests

The old store prices of 8, 20 and 45 GTP remain in the reference catalog. Sales of new chests are disabled. A matching key costs 35, 90 or 220 GTP. Opening consumes one of each and requires an empty event slot. The exact nine outcomes per tier come from `CHEST_ROLLS` in [catalog.json](godot/data/catalog.json). The same rows drive the preview and weighted draw.

| Outcome | Probability |
| --- | ---: |
| GTP below combined chest and key cost | 40% |
| GTP above combined cost | 20% |
| PP based on current production | 20% |
| Combined PP and GTP | 8% |
| 2× idle for five minutes | 8% |
| Golden Poop Shower | 4% |

Collection → Perks allows a single optional [income profile](ECONOMY.md#skin-perks). Changing appearance never selects a perk. The collection includes 59 gameplay skin IDs sharing 15 P4 materials and 12 worlds sharing 10 backdrops. Material aliases preserve purchases and earned costumes. Equipping the legacy Corny Poop ID matters for its hidden Flush achievement. Selecting a world changes local goals and visuals. Production uses the best unlocked bonus once.

Achievement progress is monotonic. Completion can unlock a costume immediately. The GTP claim is a separate, once-only action. Hidden achievements are revealed upon completion. The collection percentage is the floored mean of skin, world, completed event type, currently owned generator type and achievement fractions. An ordinary Flush can lower that live percentage while achievement progress retains its high-water mark. The final Museum of Swirl achievement can complete once all other achievements and all four other categories are complete. This breaks the original circular requirement without shifting partial thresholds.

## Verification

[ProgressionSuite](godot/tests/progression_suite.gd) compares native behavior with 116 deterministic TypeScript reference cases, including rerolls at multiple production scales, year boundaries, streak cycles, trial scoring and event payouts. Additional tests exercise unlock conditions for all 86 achievements, aliases, every chest outcome per tier, event restoration, clock rollback and claim idempotency.

Regenerate the reference from the preserved TypeScript implementation only when deliberately changing the comparison baseline. Verification leaves the committed data unchanged.

```sh
node --experimental-transform-types scripts/godot-progression-reference.mjs --check
```

The native game and its tests consume committed JSON. The reference generator is a development tool. [PLATFORM_INTEGRATIONS.md](PLATFORM_INTEGRATIONS.md) covers platform-dependent reward availability and verification limits.
