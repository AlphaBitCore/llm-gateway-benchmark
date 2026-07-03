# Upstream issue draft — agentgateway request-log store: unbounded writer inbox + silent batch drop

**Status:** DRAFT for filing at github.com/agentgateway/agentgateway (⚠ pin file paths/line numbers
and the version tag against the exact benchmarked binary before filing — see the checklist). File
this BEFORE any external mention of the benchmark result (spec §6.1).

**Version:** ⚠ VERIFY — the release binary under test (source review was at commit `85721eb`,
2026-07-02; pin whatever the benchmarked binary actually is, tag + commit).

---

## Summary

With the request-log database store enabled (`config.database.url`), agentgateway's log writer feeds
from an **unbounded in-memory channel with no backpressure and no spill**, and on a DB insert error it
**drops the in-flight batch with only a `warn!`**. Two consequences:

1. **Unbounded memory growth → OOM** when the request rate exceeds the writer's DB drain rate. The
   inbox grows without limit; RSS climbs linearly until the OS OOM-kills the process. There is no
   config knob to bound it.
2. **Silent record loss** during any DB unavailability (failover, restart, transient error): each
   failed flush discards up to `LOG_STORE_BATCH_SIZE` (64) records, logged only as a warning, with no
   retry, no spill-to-disk, and no drop counter/metric — so the loss is invisible to operators.

For a store that backs an audit/admin-UI request log, both are governance-relevant: under sustained
load it cannot durably record, and it cannot survive a routine DB restart without gaps.

## Mechanics (source-verified — ⚠ VERIFY paths/lines on the pinned version)

- **Inbox:** `crossbeam::channel::unbounded()` in `log_store.rs::setup` — no capacity bound, no
  backpressure to the request path, no overflow spill.
- **Writer:** a single thread draining the channel in batches of `LOG_STORE_BATCH_SIZE = 64`.
- **On insert error:** `flush_log_store_batch` does `warn!(...)` then `batch.clear()` — the batch is
  discarded (≤64 records lost per failed flush). No retry, no dead-letter, no counter.
- **Scope:** `log_store_enabled = enabled() && llm_response.is_some()` — LLM requests only (matches a
  typical LLM-gateway workload).
- **Payload capture:** `log.rs` (~1610–1626) builds `StoredRequestLogPayload` from `llm_response`
  unconditionally when present.

## Reproduction

1. Run agentgateway in LLM mode with the request-log store on (`config.database.url` → Postgres).
2. Drive it open-loop above the writer's drain rate (a few k inserts/s) at the 550/150 chat shape —
   e.g. `loadtest --stages '@8000:300s'`. Observe process RSS climb linearly (unbounded inbox) until
   OOM; the DB row count lags the request count by the growing queue depth.
3. Separately, at a sustainable rate, stop Postgres for ~30s mid-run, then restart. Observe that the
   requests served during the outage produce **no** rows after recovery (gaps in multiples of ≤64),
   with only warnings in the log and no drop metric.

Measured on this rig: at c6i.4xlarge (32 GiB), low concurrency was fine; raising the arrival rate
past the drain rate grew RSS to OOM in ~30s (box unreachable, needed a stop/start). See
`scripts/bench/phase-a-ceiling.sh` (open-loop governed ceiling) and `phase-b-soak.sh` (30-min soak
with a minute-15 DB restart) for the exact harness.

## Suggested fix (optional, offered as a starting point)

- **Bound the inbox** (`crossbeam::channel::bounded(N)`) and choose an explicit overflow policy —
  block the enqueue (backpressure) or drop-with-a-counter — instead of unbounded growth.
- **On insert error, don't silently clear** — retry with backoff and/or spill the batch to disk for
  re-ingest on recovery; at minimum increment an exposed `dropped_total` metric so loss is observable.
- Document the store's durability guarantees (or lack thereof) so operators know it is best-effort.

## Filing checklist (spec §6.1)

- [ ] Pin the version tag + commit of the benchmarked binary.
- [ ] Re-confirm each file path + line range on that exact source.
- [ ] Attach the minimal repro (config + loadtest stage) and the RSS-vs-time / row-count-vs-time plots.
- [ ] Record the issue number; cite it in the report wherever agentgateway's store is characterized.
