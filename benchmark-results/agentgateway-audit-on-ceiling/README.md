# agentgateway — audit-on throughput ceiling & OOM crash-point (vs nexus)

> **TL;DR** — In the main cross-gateway campaign agentgateway runs as a *bare proxy with its
> request-log store disabled*. This is the companion measurement with that **store turned ON
> (audit-on)**. agentgateway's request-log writer uses an **unbounded, backpressure-free in-memory
> queue** (no cap, no spill, no drop — confirmed by reverse-engineering the shipped v1.3.1 binary),
> so once the request rate exceeds the rate PostgreSQL can drain the queue, memory grows without
> bound and the box OOMs. We tuned PostgreSQL as hard as possible **specifically to help it survive**,
> kept the audit durable (`LOGGED`), and drove it exactly like every other gateway (closed-loop
> concurrency, same 6 tiers, 2 rounds) with automatic OOM recovery so one crash doesn't stop the run.
>
> **Result:** agentgateway's audit **drains at only ~17k rows/s** (best case, tuned PG). Any tier
> whose request rate exceeds that floods: **the two high-throughput non-streaming tiers (128 / 550)
> never sustain a single stage — they drop 74–79 % of audit records and OOM.** It only holds where
> the request rate is naturally below ~17k (large-body 12k, and streaming). By contrast **nexus, with
> the same audit fully on — and even with PII content-scanning *also* on (hooks-on) — sustains every
> tier, losslessly, and never crashes.** Two rounds reproduce identically, stage for stage.

Rig, mock, load generator and this report are built and operated by the **nexus** team; nexus is one
of the gateways under test. Everything here is reproducible from the repo (see
[Reproduce](#reproduce)); raw per-stage data is in [`steps.tsv`](./steps.tsv) and the script's own
output in [`CEILING-REPORT.raw.md`](./CEILING-REPORT.raw.md).

## Why this is a bounded measurement, not a full campaign

agentgateway exposes **no config knob** to bound, spill, or drop from the request-log queue
(`additionalProperties: false` on the database block — only a `url`). So with the store on it *cannot*
durably log at a request rate above its DB drain rate without eventually OOM-killing the box. This run
therefore measures the **governed-throughput ceiling** (Option 2): the highest sustainable audit-on
rate, and exactly where and how it crashes — recorded honestly, not hidden.

## Method & fairness

- **Driven identically to the other gateways:** closed-loop concurrency ladders, same 6 tiers
  (128 / 550 / 12k prompt sizes × non-stream / stream), same mock, same `c6i.4xlarge`. The *only*
  additions vs a normal run: (a) each stage is a separate loadtest invocation with a clean between
  (truncate `request_logs` + restart agentgateway → empty queue), and (b) a stage that OOMs is
  auto-recovered (EC2 stop/start + wipe PG) so the run continues instead of crash-looping. **2 rounds.**
- **PostgreSQL was tuned FOR agentgateway, on its box only** (`shared_buffers=8GB`,
  `synchronous_commit=off`, tuned WAL/checkpoint/bgwriter/eic). **The explicit purpose of this tuning
  is to help agentgateway *not* crash — or crash later** — by draining its queue as fast as PG
  possibly can. If it still OOMs with a fully-tuned PG, that is a limit of the gateway, not the
  database. No other gateway's datastore was touched. `request_logs` stayed **`LOGGED` (durable)** —
  not switched to `UNLOGGED` — so this is a real crash-durable audit, not a throughput trick.
- **Classification per stage:** `SUSTAINED` = ok≈100 % and memory flat (queue drains, lossless) ·
  `CLIMBING` = ok≈100 % but memory rising (queue growing, would OOM given time) · **`OOM`** = the
  gateway started failing requests (ok% collapses) and/or the box went unreachable — the crash.

## The ceiling: ~17k rows/s

Across all 16 `CLIMBING` stages (ok=100 %, queue growing, PG draining at full speed), PostgreSQL
absorbed **14.3k–20.2k rows/s, mean ≈ 17.1k rows/s**. That is agentgateway's durable-audit drain
band with a fully-tuned PG. The hard cap is the gateway's own writer (a hardcoded 5-connection pool /
64-row batches, from the binary) — no PG setting can lift it. **Any tier driving more than ~17k
req/s floods.**

## Per-tier result (2 rounds, identical)

Verdict grid (`✓`=SUSTAINED lossless · `C`=CLIMBING will-OOM · **`O`**=OOM crash), concurrency
50→1600 (12k: 50→800). v1 and v2 matched stage-for-stage.

| tier | c50 | c100 | c200 | c400 | c800 | c1200 | c1600 | agentgateway audit-on |
|---|---|---|---|---|---|---|---|---|
| 128-nonstream | C | **O** | C | **O** | C | **O** | C | **floods — 0 sustainable** |
| 550-nonstream | C | **O** | C | **O** | C | **O** | C | **floods — 0 sustainable** |
| 12k-nonstream | ✓ | ✓ | ✓ | ✓ | ✓ | — | — | ✅ 13–17k rps, lossless |
| 128-stream | **O** | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✅ 12–14k rps (c50 cold-start OOM) |
| 550-stream | **O** | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✅ 6–8k rps (c50 cold-start OOM) |
| 12k-stream | ✓ | ✓ | ✓ | ✓ | ✓ | — | — | ✅ 8.5–12k rps, lossless |

- **128 / 550-nonstream flood at every stage.** Sub-ms forwarding means even c50 drives 43–55k req/s
  and c100+ drives 88–154k — far above the ~17k drain. On the OOM stages the box crashed having
  persisted only **~21–26 % of requests (dropped 74–79 % of audit records)** before dying.
- **The stream-tier `c50` OOMs are real and reproduce in both rounds** — a cold-start burst (~76–99k
  req/s) as the just-restarted gateway opens connections; from c100 on, the stream tiers settle below
  the drain band and sustain losslessly.
- **12k-nonstream sustains** because the ~50 KB body is bandwidth-bound to 13–17k req/s — right at the
  drain band. It is the *only* non-streaming tier that holds, which shows the limit is **request rate
  vs the ~17k ceiling, not streaming vs non-streaming.**

## vs nexus — same audit on

nexus figures are from the main campaign (`../REPORT.md`), audit **hardwired on** (full request+
response bodies persisted). `hooks-off` = audit, no content scan; `hooks-on` = audit **plus** PII/
compliance content-scanning (vectorscan) — strictly *more* work than agentgateway, which only writes
one metadata row and scans nothing.

| tier | **agentgateway** audit-on | **nexus** hooks-off | **nexus** hooks-on (+PII scan) |
|---|---|---|---|
| 128-nonstream | **floods · 0 sustainable · drops 74–79 %** | 28–45k · lossless, no crash | 22–32k · lossless, no crash |
| 550-nonstream | **floods · 0 sustainable · drops ~76 %** | 33–47k · lossless, no crash | 20–29k · lossless, no crash |
| 12k-nonstream | 13–17k · lossless | 12–14k · lossless | 5–9k · lossless |
| 128-stream | 12–14k · lossless (c50 OOM) | 10–12k · lossless | 7–7.5k · lossless |
| 550-stream | 6–8k · lossless (c50 OOM) | 7–7.3k · lossless | 3.8–3.9k · lossless |
| 12k-stream | 8.5–12k · lossless | 7–9k · lossless | 4–4.7k · lossless |

### What this shows

1. **High-throughput audit (128 / 550-nonstream): not a contest.** nexus — *even with PII scanning
   also on* — sustains 20–32k req/s losslessly and never crashes. agentgateway, doing strictly less
   (one metadata row, no scan), sustains **nothing** on these tiers: it drops 74–79 % of audit
   records and OOMs the box. Doing more work, nexus stays up; doing less, agentgateway falls over.
2. **Rate-limited tiers (12k, streaming): comparable throughput, but for opposite reasons.**
   agentgateway's sustainable numbers land between nexus hooks-off and hooks-on — but only because
   these tiers' request rates sit *below* its ~17k drain ceiling by luck of body size / stream
   pacing, and even then each stream tier's c50 still OOMs. nexus sustains the same tiers by design.
3. **Root cause = backpressure.** nexus bounds its audit queue (100k cap + on-disk spill +
   `LOSS_MODE=block`), so it self-throttles to a durable rate under any load and never loses a record
   or crashes. agentgateway's queue is unbounded with zero backpressure, so it only survives where
   the offered load happens to stay under ~17k req/s.

**Bottom line:** durable, lossless audit throughput under high load — **nexus ≥20k req/s (even with
content scanning), agentgateway effectively 0** (floods and drops the majority of records). Where
agentgateway does hold (rate-limited tiers), it is by luck of offered load, not by design, and still
cold-start-OOMs.

## Reproduce

```bash
# from the control box, agentgateway provisioned WITH the request-log store on
# (ansible/roles/agentgateway → config.database enabled)
scripts/bench/measure-audit-ceiling.sh          # 6 tiers × 2 rounds, auto-recovers each OOM
# → results-archive-agentgateway-ceiling-<date>/{steps.tsv,CEILING-REPORT.md}
```

Raw data: [`steps.tsv`](./steps.tsv) (76 stages, both rounds) · script's own output:
[`CEILING-REPORT.raw.md`](./CEILING-REPORT.raw.md). nexus comparison numbers: [`../REPORT.md`](../REPORT.md).
