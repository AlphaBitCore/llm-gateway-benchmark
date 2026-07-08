# 550 non-streaming — round-3 tiebreaker (raw rounds)

The nexus 550 non-streaming tier disagreed ~13% between v1 and v2 — real saturation noise
at the top (c1600) stage, not a fault. **It was re-run for 3 more fresh rounds to settle
the value.** These are those raw rounds: same RAMP ladder as v1/v2 (`50…800,1200,1600`),
one box, produced by `scripts/bench/tiebreak.sh`, every round ok% 100.

The value published for this tier (in [`../REPORT.md`](../REPORT.md), marked †) is the
**median across all 5 rounds** — v1 and v2 (in `../v1` / `../v2`) plus these three:

| posture | v1 | v2 | r3-1 | r3-2 | r3-3 | **median → published** |
|---|---:|---:|---:|---:|---:|---:|
| hooks-off | 35258.9 | 39753.8 | 41328.0 | 36363.1 | 41050.2 | **39753.8** |
| hooks-on  | 25157.9 | 22589.4 | 22692.5 | 25663.7 | 22819.2 | **22819.2** |

Auditable — nothing cherry-picked: every round is recorded here, ok% 100 across all five.
