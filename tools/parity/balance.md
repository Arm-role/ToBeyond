# P8.3 combat calibration

Run from the project root with Godot 4.7.2.

```sh
RUNS=300 OFFSET=100 godot --headless --script res://tools/parity/check_balance.gd
```

Seeds 1–100 are for tuning. Seeds 101–400 are the comparison set. Each run starts with an unmodified deck. The bot discards orange and excess blue gems, then places the remaining gems in sorted order on free tiles. It never sees future draws. A fight times out after 100 walks and fails the test.

- base skips rewards and purchases.
- upgrades buys hand size, then HP, and skips artifacts.
- build accepts the first Elite reward if space permits. It tries hand size, the first affordable artifact while below four slots, HP, then available red conversion, level and crit cards. It never sells, rerolls or swaps.

Each policy consumes shop draws and uses the map's three-stage preview within each region. Decisions and combat duration affect later random draws, so matching initial seeds does not guarantee identical shops. The results measure the combined policy, not the effect of an individual item. They do not measure human difficulty or usability.

For 100 or more runs the automated build check requires at least 70% past stage 5, at least 45% past stage 10 and 20–70% past stage 15. These provisional bands flag large changes. Check boss-specific wins over entries separately. The old stats can be replayed by copying this test into a clean checkout of 9a4a3d3 and removing the new table length checks. The old build will fail the new thresholds.

The separate check_progression.gd exercises UI transitions with forced victories. Do not count its screenshots as combat outcomes.
