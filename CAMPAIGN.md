# Room campaign and rewards

## R01 through R05

The project entry scene [campaign.tscn](godot/main/campaign.tscn) enables the chapter campaign.
The base scene remains a fixture for the previous campaign. Previously converted
v6 saves keep using the chapter rules even when opened through the base scene.
The native route uses [125 stable catalogue IDs](godot/data/balance/eras.json)
and [24 illustrated sheets](godot/assets/eras). Each room has its own seat
anchor. The album shows all discoveries. Entering a new room selects it,
and any unlocked seat in the current chapter can be selected again.

| Chapter | Era | Toilets at local F | Generator introduced |
|---|---|---|---|
| R01 | Before inventions | 0, 2, 5, 10, 15 | Leaf Collector |
| R01 | The first cities | 20, 25, 30, 35, 40 | Canal Builder |
| R01 | Middle Ages | 45, 50, 55, 60, 65 | Cooper's Apprentice |
| R01 | Master artisans | 70, 75, 80, 84, 88 | Faience Master |
| R01 | The royal court | 91, 94, 96, 98, 100 | Royal Plumber |
| R02 | Age of steam | 0, 2, 5, 10, 15 | Steam Engineer |
| R02 | City waterworks | 20, 25, 30, 35, 40 | Piston Pump |
| R02 | Home and city | 45, 50, 55, 60, 65 | Renovation Crew |
| R02 | Extreme conditions | 70, 75, 80, 84, 88 | Pressure Technician |
| R02 | Space program | 91, 94, 96, 98, 100 | Rocket Engineer |
| R03 | Orbital station | 0, 2, 5, 10, 15 | Orbital Mechanic |
| R03 | Moon base | 20, 25, 30, 35, 40 | Lunar Miner |
| R03 | Mars | 45, 50, 55, 60, 65 | Martian Agronomist |
| R03 | Giant planets’ moons | 70, 75, 80, 84, 88 | Cryogenic Pump |
| R03 | Kuiper Belt | 91, 94, 96, 98, 100 | Kuiper Probe |
| R04 | Between the stars | 0, 2, 5, 10, 15 | Photon Drive |
| R04 | Alien biospheres | 20, 25, 30, 35, 40 | Symbiotic Filter |
| R04 | Galactic ports | 45, 50, 55, 60, 65 | Harbor Tug |
| R04 | Stellar civilizations | 70, 75, 80, 84, 88 | Stellar Power Plant |
| R04 | Intergalactic space | 91, 94, 96, 98, 100 | Galactic Relay |
| R05 | Observatory | 0, 2, 5, 10, 15 | Radio Telescope |
| R05 | Neutron stars | 20, 25, 30, 35, 40 | Pulsar Dynamo |
| R05 | Binary systems | 45, 50, 55, 60, 65 | Tidal Turbine |
| R05 | Accretion disk | 70, 75, 80, 84, 88 | Plasma Rotor |
| R05 | Event horizon | 91, 94, 96, 98, 100 | Gravity Collector |

Every successful Flush clears PP, gross earnings, generators and their level
milestones, and grants one F and one FP. At F20, F45, F70 and F91 in each
chapter the same transaction is a Flood. It clears PP upgrades, advances the
era and multiplies production and taps by another 1.5.

F100 opens the Royal Bathroom in R01, the Rocket Lavatory in R02, the
Heliopause Gate in R03 and the Intergalactic Throne in R04. Players can
stay in each room or confirm Prestige to open the next chapter.
Prestige grants GP and resets PP, F, FP, Flood bonuses, generators, PP upgrades
and active seats. The Prestige multiplier is ×10 in R02, ×100 in R03,
×1,000 in R04 and ×10,000 in R05. Astronomer’s Shift opens at R05 F0.
At R05 F100 players unlock the Heart of the Black Hole and can keep
buying and playing. The route ends there after 500 Flushes including
20 Floods and four separate Prestiges.

On a new account the first three lifetime milestones after Prestige occur
at R02 F25, F50 and F75. R02 F100 awards 150 GTP and the Void Poop costume
at lifetime 200. R03 F25 increases the Pipe Master rank at 225 and F50 awards a frame and
250 GTP at 250. These are one-time grants. Local F still governs toilets
and generators on imported saves with a higher lifetime total.

GTP, permanent upgrades, owned items, remaining stock timers, ad limits and
discoveries belong to the account. The separate Renovation page uses the old
room IDs for its optional objectives, trophies and 15 vault reward slots.
Selecting an objective does not change the campaign picture. The old best-room
multiplier is inactive. Bonuses based on active rooms count at most 15 seats.
The [simulation report](docs/ERA_BALANCE.md) covers prices, timing and tradeoffs.

## Earlier campaign and retained renovation objectives

The Toilets menu lists all 15 rooms in ascending Flush order. A new player starts in Grimy Bathroom. Every subsequent room opens automatically when the best Flush count reaches its threshold, even if the player stays in the first room. Existing destinations and the current selection persist. The final Coming soon tile has no ID, bonus or collection progress.

Switching rooms keeps the highest unlocked production bonus for taps and passive income. Golden Delta provides the highest room bonus. The Royal Bathroom unlocks at 100 alongside the separate permanent production milestone and Final Poop.

## Room objectives

Room goals are optional. The first 11 rooms award one throne part for any two completed objectives. Progress records the best observed value in the selected room. Generator and upgrade goals sample the current run. Reaching a milestone survives a reset, but buying the same first level in multiple runs does not accumulate levels. Placement is free and parts can be reused. A perfect room has all three goals and grants a trophy.

| Room | Flushes to enter | Bonus | Goal 1 | Goal 2 | Goal 3 |
| --- | ---: | ---: | --- | --- | --- |
| Grimy Bathroom | 0 | 0% | Plunger Intern level 10 | 3 generators | Catch a single golden target |
| Castle Keep | 2 | 5% | 2 generators at level 10 | 3 upgrade levels | Pass an inspection |
| Haunted Stall | 5 | 8% | 3 generators at level 10 | Reach 100 PP/s | Catch 5 rain targets across events |
| Brassworks | 10 | 10% | 4 generators | 2 generators at level 25 | Clear a Mega Clog |
| Neon Sprawl | 15 | 15% | 5 generators | 5 idle upgrade levels | Reach maximum combo |
| Ice Chamber | 20 | 20% | Earn 500,000 idle PP including claimed offline PP | 3 generators at level 25 | Win 2 event types |
| Renovated Bathroom | 25 | 25% | Own the first 3 generators | Switch on 2 side lights | Perfect Grimy Bathroom |
| Bamboo Spa | 30 | 30% | 6 generators | 1 generator at level 50 | Pass 2 inspections |
| Marble Suite | 35 | 35% | 1 generator at level 50 | 10 upgrade levels | Earn 3 earlier trophies |
| Royal Chamber | 40 | 40% | 5 generators at level 25 | Light both sides of the hall | Win 3 event types |
| Palace Vault | 50 | 50% | 2 generators at level 50 | Fit 4 parts into the vault lock | Clear 3 Mega Clogs |
| Copper Works | 60 | 80% | 2 generators | Catch a golden target | Flush twice here |
| Glass Reservoir | 70 | 100% | 3 generators | Catch 2 golden targets | Flush 3 times here |
| Golden Delta | 85 | 120% | 4 generators | Catch 3 golden targets | Flush 4 times here |
| Royal Bathroom | 100 | 75% | Place all 11 parts | Flush in this room | Earn the 11 trophies in the rooms with parts |

Coronation is an optional reward for assembling the throne and completing another objective at a best count of at least 100. Earlier saves retain access to a previously earned throne even below 100. Pre-campaign saves also receive their original route credits. The [Flush curve](ECONOMY.md#flush-requirement) preserves the imported run.

[Expansion tuning](godot/data/balance/expansion.json) sets roomFlushes by stable room ID. The underlying [catalog](godot/data/catalog.json) order still indexes the album, vault and [objectives](godot/data/rooms.json). Only the travel route is sorted by threshold.

## Visible repairs

In the original rooms after Grimy Bathroom each finished goal clears one third of the shading regardless of its position in the journal. Partial progress clears up to three quarters of its own share. The remaining quarter clears on completion. The light in the renovated bathroom stops flickering at two goals. The throne shows all eleven steps through the seat, supports and increasing light.

Completing all three goals reveals the trophy. The castle crest uses the cloth on the shelf, the ghost appears inside the painted mirror and the marble mosaic follows the brass wall trim. The room journal shows the active finish or sound and offers the other option on the button.

## First bathroom

The map and playfield use the current finish of the first room. Zero or one completed objective keeps Grimy Bathroom. Two show Fresh Bathroom and three show Emerald Bathroom. Returning after a Flush keeps the painting. The original L1 artwork remains available to the alternate seventh room.

## Vault

Room rewards, purchases and other chest grants share one inventory row per tier. The store sells chests and matching keys independently. Only keys above the combined chest count for their tier can be exchanged for their full GTP price.

| Tier | Chest condition | Free key | Chest cost | Key cost |
| --- | --- | --- | ---: | ---: |
| Regular | Each newly repaired room | First chest and every third | 8 GTP | 35 GTP |
| Silver | Every two different perfect rooms | Every second silver chest | 20 GTP | 90 GTP |
| Golden | Perfect all 3 rooms in a fixed chapter | Every second golden chest | 45 GTP | 220 GTP |

The five reward sets use original catalog slots 1–3, 4–6, 7–9, 10–12 and 13–15. The last two sets group Royal Chamber, Palace Vault and Royal Bathroom together, then Copper Works, Glass Reservoir and Golden Delta. The menu has no chapter separators.

[ChestInventory](godot/core/progression/chest_inventory.gd) uses saved room scores and [milestone intervals](godot/data/vault.json) to prevent repeat grants on Flush or reload. Each opening uses one chest and one matching key for a single draw from the [tier reward table](ECONOMY.md#chest-rewards). The game uses room stock first. Previously banked production and idle boosts remain claimable.

## Events

A single golden target falls continuously for four seconds. Its 180-second cooldown starts on completion, expiry or cancellation by Flush. A catch pays 40 taps. Golden Poop Rain pays three seconds of production per catch. Both roll independently for 5 GTP at 2% per catch. See [native event tuning](godot/data/balance/gold.json).

## Pacing in 1.3.0

The comparison uses identical seeds on 1.2.1 and 1.3.0. Times measure scripted foreground gameplay. Ten runs per short route used four taps per second, purchases every five seconds and reward claims every 15 seconds. The complete campaign routes each used three seeds, paid for missing keys, collected all 12 trophies and ended at 26 Flushes. Times use hours, minutes and seconds.

| Median milestone | 1.2.1 | 1.3.0 |
| --- | ---: | ---: |
| GTP at one hour without spending | 921.5 | 600.5 |
| First gold chest earned | 0:15:37 | 0:15:37 |
| First gold opened, no prior GTP spend | 0:15:49 | 0:15:49 |
| First gold opened, 300 GTP already spent, moving on | 0:17:16.5 | 0:38:24.5 |
| First gold opened, 300 GTP already spent, staying in room 3 | 0:17:06.5 | 0:42:15 |
| 36 objectives, single orders | 7:13:16 | 7:35:06 |
| 36 objectives, ×10 and MAX | 2:25:56 | 3:58:01 |

The 300 GTP basket includes Coffee, Pirate and regular and silver keys. The gold key costs another 220. In room 11, reaching the gate for room 12 took a further median 4:00:53 with single orders or 1:36:47 with bulk orders after all three local objectives. This is a pacing risk for playtesting. The routes do not establish human session duration or time to coronation.

## Reproducible simulations

The following measurements and the tuning notes at the end of this file are historical 1.2 data. The optional runner uses the rules in the current checkout. The later comparison above also exercised an external bulk-order and spending harness.

Run from the repository root after importing the project using Godot 4.7.2. The optional [runner](godot/tests/campaign_pacing.gd) uses in-memory saves and the production economy, events, progression and offline reward classes. The first argument offsets both random seeds. The second sets seconds away per active half hour. The optional third argument stops after choosing the first golden reward.

```sh
for offset in 0 1 2
do
    godot --headless --path godot --script tests/campaign_pacing.gd -- "$offset" 0
    godot --headless --path godot --script tests/campaign_pacing.gd -- "$offset" 0 chapter
done
godot --headless --path godot --script tests/campaign_pacing.gd -- 0 3600
```

All runs start on 14 December 2026 at 12:00 UTC. Seeds start at 1234 for taps and 3456 for events. The script advances 100 ms at a time with four taps per second, replacing at most one tap per second with a visible pickup. Every five seconds it attempts one purchase, favoring the first two goals and then the highest affordable advisor score. It claims available tasks and achievements every 15 seconds. The route places free items and waits for both primary goals before leaving. Flush checks run every five seconds outside events. The main route spends no GTP and uses no ads, automation or Daily Drop. The chapter route waits for all three goals and buys a golden key if needed.

| Active run | First regular | First silver | First Flush | Fifth Flush | Enter throne | Repair throne |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Offset 0 | 3:14 | 8:24 | 5:35 | 24:55 | 7:02:41 | 7:42:46 |
| Offset 1 | 1:25 | 6:53 | 4:15 | 24:55 | 6:58:06 | 7:37:31 |
| Offset 2 | 3:00 | 11:50 | 5:50 | 23:55 | 7:00:11 | 7:39:36 |

Short times are minutes and seconds. Throne times include hours. All three active runs reached 9 Flushes by one hour, entered room 12 after Flush 25 and repaired the throne after Flush 26. None earned gold on this route. Alternating 30 minutes active and 60 minutes away at offset 0 reached the throne at 19:45:41 elapsed and repaired it at 21:24:51, including 7:24:51 active. There were 13 nonzero offline claims. Each run checked that its final save decoded successfully.

| Perfect first chapter | Gold earned | GTP at award | Golden reward equipped (historical) |
| --- | ---: | ---: | ---: |
| Offset 0 | 13:27 | 434 | 13:39 |
| Offset 1 | 44:35 | 718 | 44:47 |
| Offset 2 | 17:06 | 439 | 17:18 |

## Tuning limits

- The December proposal measured the old game at 39:35 median to the last room. Its growing-threshold trial predicted 9–10 Flushes after one hour. The implemented route reached a median 7:00:11 to the last room. The old script used different shopping priorities and no repair gates. This comparison cannot isolate the effect of the curve.
- In all three perfect-chapter runs the player could already afford a golden key. The event schedule dominated the wait. Measure achievement income, key spending and optional revisits in a larger sample before changing payouts. The second experimental reduction to FP and golden rewards was excluded.
- Bamboo Spa uses two existing inspections for its rhythm goal.
- These simulations test reachability with scripted choices. They do not measure human engagement, visual clarity, tap accuracy, controller input or battery use. Test the first three rooms with real players and compare active and idle routes. Natural play to coronation, full trophy completion and post-100 pacing remain unmeasured.
