# GTP purchase regression

Base c63abdc, internal 100012. Play listener and resume query reported the same token. Cloud Run showed two verify requests followed by settle 200 and 400 for each of two purchases. The original wallet received 100 and 50.

- [x] Local Java 21 tests for overlapping deliveries, late callbacks, retries, separate tokens and explicit durable restore.
- [x] Local Godot 4.8 headless retention suite, 209 checks including PL/EN at 320×568, fresh 100 GTP, live removal of the bonus, repeat 50 GTP and unchanged Play price.
- [ ] On Play internal, use a license tester and a save without a previous purchase of the selected pack. Expect one verify and one settle per successful token. Verify two settled test rows and a 150 GTP increase. A save that already redeemed the bonus must show 50 GTP immediately. No reset of live balances.

## Refund debt regression (base 98cc3b4)

- [x] Reproduced the balance cap before the fix. Godot 4.7.2 expansion suite passed 122 checks, including duplicate delivery, failed write rollback, first bonus, reset, store reload, reward and purchase repayment. Signed wallet layout passed 324 cases in PL/EN.
- [x] Cloud restore fixture passed. Backend passed 19 unit tests. Locally passed seven Godot envelopes through Python decode and advance with simulated receipt verification. Expected balances were 0, 100, 27, -23, -23, -13 and 37.
- [ ] Deploy the backend and matching Android build together on internal testing. Older clients clamp debt to zero and can fail synchronization. Update all test devices before issuing a new test refund. Use a fresh transaction. Previously settled refunds lack the historical shortfall and must not be replayed.
- [ ] Verify on Play that a new refund exceeds the remaining balance, survives restart and cloud recovery, then earn GTP and purchase a repeat pack. Confirm the full refund is counted once in cloudSpent and the first bonus remains used.
