# GTP purchase regression

Base c63abdc, internal 100012. Play listener and resume query reported the same token. Cloud Run showed two verify requests followed by settle 200 and 400 for each of two purchases. The original wallet received 100 and 50.

- [x] Local Java 21 tests for overlapping deliveries, late callbacks, retries, separate tokens and explicit durable restore.
- [x] Local Godot 4.8 headless retention suite, 209 checks including PL/EN at 320×568, fresh 100 GTP, live removal of the bonus, repeat 50 GTP and unchanged Play price.
- [ ] On Play internal, use a license tester and a save without a previous purchase of the selected pack. Expect one verify and one settle per successful token. Verify two settled test rows and a 150 GTP increase. A save that already redeemed the bonus must show 50 GTP immediately. No reset of live balances.
