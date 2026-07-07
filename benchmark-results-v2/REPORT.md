# benchmark-results-v2 — 6-gateway dual-round (itech main)

On-demand itech rig (`gw-bench`, us-east-2, c6i.4xlarge, db+gw same-box). Two rounds per
gateway (`v1`/`v2`), one box at a time. Runs alongside the original `benchmark-results/`
(kept for comparison). **agentgateway is not in this round** — its request-log DB store is
unbounded and would OOM at full campaign rate, so it is measured separately at a bounded
rate (see the audit-on ceiling report).

## Provenance (all built from source by `scripts/build-box.sh`)

| component | repo | ref | sha |
|---|---|---|---|
| nexus (×3 + cp-ui) | `itechchoice/abc-nexus-gateway` | main | `b065cffd` |
| mock | `itechchoice/nexus-mock-provider` | main | `1c87ccb` |
| loadtest | `itechchoice/nexus-loadtest` | main | `87b26f0` |

Third-party gateways install themselves at provision time. nexus audit config is stock
(audit queue 100k, GOMEMLIMIT auto 70%, spillblock spool 50GB, upstream pool 50000).
Dates: 2026-07-06/07.

## Cross-gateway throughput — dual-round avg RPS, hooks-off / bare-proxy

| tier | **nexus** | tensorzero | bifrost | kong | portkey | litellm |
|---|---:|---:|---:|---:|---:|---:|
| 128-nonstream | **40616** | 24017 | 27253 | 20130 | 9579 | 1542 |
| 128-stream | **12210** | 4459 | 3558 | 8655 | 4311 | 182 |
| 550-nonstream | **37507** | 17176 | 22444 | 18424 | 9056 | 1522 |
| 550-stream | **9038** | 1503 | 1208 | 5650 | 3004 | 101 |
| 12k-nonstream | **15910** | ~3700 ⚠️ | 8575 | 9811 | 4749 | 1425 |
| 12k-stream | **10040** | 1358 | 1311 | 6420 | 3046 | 207 |

## nexus hooks-on (with audit) — dual-round avg RPS

| tier | RPS | vs its hooks-off |
|---|---:|---:|
| 128-nonstream | 26097 | −36% |
| 128-stream | 13198 | +8% |
| 550-nonstream | 23874 | −36% |
| 550-stream | 8380 | −7% |
| 12k-nonstream | 8472 | −47% |
| 12k-stream | 6355 | −37% |

## Ranking

nexus is first on every tier. Streaming margins are largest (nexus vs kong 1.5–1.9×,
vs bifrost 3–8×, vs tensorzero 3–7×, vs litellm 48–90×). Among third parties: **kong**
has the strongest streaming; **bifrost/tensorzero** are strong non-stream but weak
streaming; **portkey** is mid; **litellm** is an order of magnitude slower (Python).

## Caveats — read before trusting numbers

- **tensorzero 12k-nonstream headline is inflated.** Raw v1 headline 7934 has **ok%=52.7**
  (the peak stage fails at high concurrency); true sustainable throughput is **~3700**
  (v2 peak, ok 100%). tensorzero is unstable at 12k large-body high concurrency. All its
  other tiers are ok% ≥ 99%.
- **nexus high-variance tiers (not rerun):** `550-ns-hooksoff` ±13% (this is a
  CPU-saturated tier — real, not noise), `128-ns-hookson` ±11%, `12k-ns-hooksoff` /
  `12k-st-hooksoff` ±8%. 3 of 4 are **v1 > v2**, consistent with second-round accumulation
  (PG truncated but not VACUUM'd, Go heap fragmentation) rather than the first round being
  favoured. Left as dual-round; treat these four as ±10%.
- **All other 5 gateways**: every tier ok% ≥ 99%, dual-round spread < 3%.
- All headline RPS = peak-stage; always cross-check the per-stage `report.md` for ok%.
