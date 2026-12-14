# Gameplay, motion and sound QA

The baseline for this pass is the Godot game on master at 6bb63b9. All 34 audit items have changes in this branch. The table describes observable behavior and regression coverage. Device acceptance, extended listening and store readiness are separate checks. Test commands are in [TESTING.md](../../TESTING.md).

## Audit ledger

| ID    | Change in the native game                                                                                                               | Verification                                                                                                         |
| ----- | --------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------- |
| PC-01 | Only the top dialog accepts focus. Reset requires the active confirmation and a clear modal stack.                                      | Interaction tests check Tab, Shift+Tab, Enter, the live balance and save files. X11 key delivery was also exercised. |
| PC-02 | The playfield consumes Space before a previously focused purchase can fire.                                                             | A real pointer purchase and Space increased the tap counter from 45 to 46 without buying another level.              |
| PC-03 | Daily Dump handles one tap per Space press and ignores key repeats.                                                                     | Click then Space gives two hits. The interaction runner exercises 30 and 60 FPS.                                     |
| PC-04 | Wallet rows reflow as the labels grow.                                                                                                  | Wallet layout checks include extreme exponents and narrow widths.                                                    |
| PC-05 | Exact integers survive normalization for display. Fractional balances still floor.                                                      | Checked 0 through 999 in both languages and retained the reference economy suite.                                    |
| PC-06 | The event clock waits for an accessible playfield. A shortcut returns to the field.                                                     | A chest paid once and left 15 seconds of rain after a 20-second delay.                                               |
| PC-07 | Completed tasks cannot be rerolled. The final grant rechecks eligibility and the UTC day.                                               | Progression and provider tests cover late responses.                                                                 |
| PC-08 | Owned and purchasable appearances have distinct treatments and a larger preview.                                                        | 59 distinct still renders without labels or idle movement. Prices and ownership IDs remain unchanged.                |
| PC-09 | Bounded voices, mix headroom and a shared limiter protect the output.                                                                   | Zero clipped samples in the captures below.                                                                          |
| PC-10 | Navigation uses shorter translations and responsive spacing.                                                                            | Layout sweep in English and Polish down to 320 × 568.                                                                |
| PC-11 | Zoom controls show the effective limit and stop at the available range.                                                                 | Wallet and settings checks at multiple requested scales.                                                             |
| PC-12 | Notices have a reserved row. Results take priority over grouped achievements.                                                           | Interaction and event checks cover queued notices and space for targets.                                             |
| PC-13 | Rain uses three separate target lanes.                                                                                                  | Event tests include seed 1234, two touch inputs and a mouse click.                                                   |
| PC-14 | Odds show the current PP equivalent. A warning appears before opening at 0 PP/s.                                                        | Panel and chest tests retain the nine weighted outcomes per tier.                                                    |
| PC-15 | Ending a trial clears the abandon prompt and shows the result once.                                                                     | Interaction runner expires a trial with the prompt open.                                                             |
| PC-16 | Back preserves the choice when a double reward is available. Single-option claims retain the basic path.                                | Offline dialog and claim idempotency checks.                                                                         |
| PC-17 | Settings rebuilds restore the focus target and scroll position.                                                                         | Language, FPS and keyboard navigation checks.                                                                        |
| PC-18 | Frenzy uses separately layered glow and complete, material-matched arms.                                                                | Wardrobe and presentation coverage of the base silhouettes.                                                          |
| PC-19 | Face placement and apparent size follow the visible silhouette.                                                                         | Anchors calibrated for 15 base shapes. Rendered wardrobe checked without idle motion.                                |
| PC-20 | The view groups gains over 150 ms and keeps critical values separate.                                                                   | Event checks include both lanes during rain. Each underlying tap still settles individually.                         |
| PC-21 | Claimable achievements get a count and filter. Hidden entries retain their reveal rules.                                                | Panel checks cover ready and empty states.                                                                           |
| PC-22 | Royal upgrades have a direct entry and collapsible groups.                                                                              | FP gates access and GTP pays for upgrades, as in the catalog.                                                        |
| PC-23 | Event receipts show the goal, measured result, reason and reward.                                                                       | Rhythm shows the 55% threshold. Rain includes PP already credited by pickups without paying it twice.                |
| PC-24 | Consistent localized labels and separate mm:ss clocks show duration and cooldown.                                                       | Timers checked in both languages.                                                                                    |
| PC-25 | Muting effects silences active voices while music continues.                                                                            | Measured below −60 dBFS after 2.018 ms on the test output.                                                           |
| PC-26 | Per-clip playback offsets compensate for leading silence while preserving the original MP3s.                                            | Measured onset spread below 1 ms across four variants at the mixer output.                                           |
| PC-27 | Results take sound priority and purchases have distinct cues for generators, upgrades and skins.                                        | Audio runner covers voice limits and priority.                                                                       |
| PC-28 | Worlds 11 and 12 use different light, decorations and transitions over the existing world 10 artwork.                                   | All 12 backdrops rendered distinctly.                                                                                |
| PC-29 | The skippable tutorial leads to the first generator and explains the PP/s increase.                                                     | First-purchase panel and interaction checks.                                                                         |
| PC-30 | Wallet and multiplier controls open a scrollable currency and CPS guide.                                                                | Wallet runner checks the 44-unit minimum multiplier width.                                                           |
| PC-31 | Quick shop shows the current objective and shortcuts. Auto explains the unlock and offers a strategy preview.                           | Desktop panel and locked state captures.                                                                             |
| PC-32 | Import validates the candidate and compares progress and timestamps before confirmation.                                                | Persistence and dialog tests cover invalid input, preview and cancellation.                                          |
| PC-33 | Two selectable scores, independent music and effects controls, previews and reactive levels.                                            | Audio and persistence tests plus decoded loop checks below. Long-session listening on speakers remains open.         |
| PC-34 | Hinged wood, silver and gold models and a Flush vortex replace the step sequence. A skip action and reduced motion preserve the result. | 1,337 reward checks cover 27 payout rows, both languages, input duplication, skipping and reduced motion.            |

## Reproduction and limits

Godot 4.7.2 on Linux used the Compatibility renderer under X11 with Mesa llvmpipe for viewport capture. Headless checks use a separate data directory. The geometry sweep covered 2,898 views in 126 size, language and scale combinations, including 630 dialogs. A follow-up stress pass combined two gain lanes, frenzy, a large balance and rain in 14 rendered configurations. These are desktop viewport tests. Physical touch accuracy, haptics, mobile GPU cost and battery use require devices.

The audio run captured 2,781,696 stereo frames from an ALSA file output at 44.1 kHz. Each rate below ran for four seconds per score. The largest true peak in these six bursts was −4.3 dBTP. No sample reached clipping. The onset and mute measurements exclude phone drivers and speaker latency.

| Score                 |    Loop |  5 taps/s | 10 taps/s | 16 taps/s |
| --------------------- | ------: | --------: | --------: | --------: |
| Tiles at Dusk, 80 BPM |    48 s | −6.7 dBTP | −4.3 dBTP | −4.6 dBTP |
| Still Water, 72 BPM   | 53.33 s | −7.2 dBTP | −4.8 dBTP | −5.2 dBTP |

Accelerated decoding of 39,690,000 frames per score exercised 15 minutes of material with 18 and 16 loop crossings respectively. This verifies continuity of decoding. A listening session remains necessary for fatigue, speaker quality and preference.

The 30-day simulated replay completed with 18,000 taps, 360 purchases, 25 offline claims and four Flushes. Steam and Google Play account flows, billing and production signing remain subject to the [release checks](../../MIGRATION_PLAN.md).

## Local build check

The full native runner passed all six GUT entry points and 3,470 checks across nine additional headless runners. The economy suite compared 323 TypeScript vectors in 3,288 assertions. Seven X11 runners repeated overlapping coverage with 3,319 checks. These figures count checks inside runners, not individual user journeys. A clean archive exported Linux and Windows x86-64 packages. The Linux executable started both headless and in X11. The Windows executable passed local PE32+ verification. Check the pull request workflow for operating-system launch and Android packaging results.

The scene profiler sampled 120 frames per case at 1280 × 800 using llvmpipe and the Dummy audio driver with a 60 FPS cap. Idle averaged 60.01 FPS (p95 16.82 ms), tapping 60.01 FPS (p95 16.93 ms) and rain 59.56 FPS (p95 17.60 ms). The slowest rain frame took 34.13 ms. This short software-rendered sample cannot establish sustained frame rates on mobile.
