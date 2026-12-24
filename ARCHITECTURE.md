# Runtime architecture

## Responsive game surface

GameRoot moves a single navigation control between the desktop rail and the bottom bar. Dashboard shares the same controls and wallet across sizes. NoticeFeed is a sibling of the layout, anchored to the field or panel and transparent to input. New receipts cannot change the allocated height of the shop or playfield. Quick Shop pins existing recommendations for one visit. A purchase updates bindings without replacing the focused button.

## Campaign

RoomCampaign owns monotonic local task counters. Progression passes gameplay outcomes to it and reconciles unlocks before notifying the views. ChestInventory uses room scores to grant each milestone once. Campaign openings draw one unowned decoration from the current candidates. Inventory openings use [ChestDrops](godot/core/progression/chest_drops.gd) for both the displayed odds and the draw. The same [table](godot/data/balance/chest_drops.json) identifies the items excluded from wardrobe purchases. The production model reads the strongest unlocked bonus. RoomPage and Dashboard use the same task projection and purchase suggestions. A native drawing layer renders room upgrades and equipped decorations. A shader animates facial features independently of click frequency.

## Reward presentation

GameSession owns settlement. The modal stack isolates keyboard focus and the playfield reports accessibility to the event clock. A receipt can safely outlive its animation. Skipping and reduced motion reveal the existing result without another game action. [ChestStage](godot/motion/chest_stage.gd) animates the chest and key, then presents the committed reward. The strip uses an independent random stream for the surrounding cards. The Flush view uses prebuilt 3D meshes, a transient rendering viewport and a shader. Gain labels group ordinary and critical amounts independently. The wallet reads full precision state before formatting.

## Ownership

`main/main.tscn` owns one `GameRoot`. It composes child Controls, a clock, audio players and a platform node. The session, catalog and domain classes are plain typed GDScript objects or Resources. There are no mandatory global autoloads, browser bridge or network bootstrap requests. The same ownership graph runs on all targets.

| Code in godot/ | Responsibility |
| --- | --- |
| main/main.gd, main/game_session.gd | Scene lifetime, routing, command validation, service callbacks and durable boundaries |
| data/game_catalog.tres and game_catalog.gd | Resource holding the JSON source path, shared catalog lookup, artwork resolution and native translation loading |
| core/economy | Big, production factors, shop quotes, advice, Auto-Buy, tap state, free GTP conversion and prestige |
| core/progression | UTC calendar, missions, Daily Dump, events, chest outcomes, collection, skin perk entitlements and goals |
| core/persistence | Default schema, import validation, version transitions, checksum, recovery and offline claims |
| ui, ui/panels | Native theme, responsive layout, pooled floating values, event targets, dialogs and scrollable pages |
| services/game_audio.gd | Four offset-corrected MP3 variants, bounded voices, priority cues, two initial Ogg scores, an unlockable third score, room ambience and a limited output bus |
| platform | Capability detection, purchase, rewards, consent, cloud, achievements, reminders and analytics |
| tests | GUT-compatible suites, deterministic oracles, scene checks and profilers, excluded from game exports |

## State and notifications

The shared mutable save retains the original camelCase field names. It is a dictionary validated at the persistence boundary. Typed services and resources surround it. Dynamic fields, provider responses and JSON data still require runtime validation. Each session installs its own economy, progression and notification bindings. Import or reset replaces that graph. A generation counter rejects late reward callbacks for superseded players.

A tap computes provisional power, then crit, splash and chain effects, updates the counters and reports challenge metrics. Progression handles event and collection consequences. Successful commands notify observers. The UI shows the result and controls never credit the wallet. A changed balance can refresh the HUD immediately. Panel updates are throttled to approximately four per second with immediate refresh after transactions. Reopening a page detaches and queues the old Controls for deletion after input processing.

A 100 ms timer reads actual elapsed monotonic time. The economy splits intervals at boost expiry, frenzy and Auto-Buy boundaries. Combo production integrates across its threshold. Idle rewards on resume use a separate UTC calculation. Suspend stops the clock and saves, resume resets the monotonic baseline. A long unreported gap also uses the offline path. Local time cannot distinguish a valid long absence from every deliberate clock change. See [SAVE_SYSTEM.md](SAVE_SYSTEM.md).

## Rendering and packaging

Portrait uses a single active panel or playfield. Wide windows show the stage alongside a persistent panel. The window scale tracks the pixel dimensions, preference and minimum usable size. The mobile inset calculation uses the display safe rectangle. The renderer is Compatibility. Imported PNG limits range from 256 pixels for compact art through 1,536 for backdrops. Body, face, background, animated sequence frames and auras are loaded separately. Fourteen reusable number labels and three target buttons bound simultaneous click effects. Reduced motion suppresses bounce, floating numbers, auras and interpolation, and selects the final frame of reward sequences.

The native catalog is committed. A one-way Node script reproduces it from the reference content for parity checks. Runtime code reads Godot resources and data files alone. Raw reference graphics have separate native paths so copying the Godot directory yields a self-contained project. Git can share their binary objects with the original assets. Store adapters are selected by live capabilities. Tests can supply isolated saves and providers without modifying the running project.
