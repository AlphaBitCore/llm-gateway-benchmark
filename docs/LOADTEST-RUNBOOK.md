# Load-test runbook

Self-contained guide to drive the benchmark rig and produce a report. You do not
need any context from the session that built this — everything is here.

## What is deployed (itech-aws `gw-bench`)

Four host-native boxes in one VPC subnet, one security group (all boxes reach each
other on every port over the **private** subnet):

| box | role | public port(s) | private endpoint the gateways/loadtest use |
|-----|------|----------------|--------------------------------------------|
| mock | shared OpenAI-compatible upstream | `:3062` | `http://<mock-priv>:3062` |
| nexus | Nexus gateway (+ cp-ui, CP, Hub, PG/Redis/NATS) | `:3050` (gateway), `:443` (cp-ui) | `http://<nexus-priv>:3050` |
| bifrost | Bifrost gateway | `:8080` | `http://<bifrost-priv>:8080` |
| loadtest | the Go `loadtest` generator (the only load tool) | — | drives the others |

All gateways forward to the **shared mock**, which returns `id == chatcmpl-llm-mock`
— that string is the smoke signal that routing works end to end.

Public IPs + private IPs are in `ansible/inventory.ini` (generated from the stack
by `scripts/gen-inventory.sh <stack> <key.pem> <region>`).

## Accessing the Nexus admin UI (cp-ui)

- Open **`https://<nexus-public-ip>/`** (HTTPS, not HTTP).
- The cert is **self-signed** → the browser shows a warning. Click *Advanced →
  Proceed*. This is expected for a benchmark rig; HTTPS is required because the
  login flow uses WebCrypto (`crypto.subtle`), which browsers only expose in a
  secure context (HTTPS or localhost). Plain HTTP at a public IP cannot log in.
- Login: **`admin@nexus.ai`** / **`nexus-demo`** (seeded).
- The gateway API on `:3050` stays plain HTTP and is unaffected (load tests use it
  directly with a virtual key).

## Running a benchmark

```bash
cp scripts/bench/bench.env.example scripts/bench/bench.env   # edit knobs (gitignored)
scripts/bench/bench.sh                                        # full cycle
```

`bench.sh` runs, in order: **clean** (truncate the per-gateway traffic tables + flush
Redis, then *verify* empty — fails if any data remains) → **setup** (nexus hooks
on/off) → **restart** (cold gateway processes) → **health** (every gateway must route
to the mock) → **cooldown** (settle + poll CPU until the box is idle, so the previous
round's heat doesn't bleed in) → **run** + **monitor** (server-side CPU) → **report**.
Each round therefore starts on a clean, cold box. Tune via `COOLDOWN_SECONDS` /
`COOLDOWN_CPU_PCT` in `bench.env`.

Results land in `results/<run-id>/report.md` (per-stage RPS, ok%, p50/p95/p99) plus
`monitor/` (per-box resource CSV — CPU%, loadavg, memory%, disk usage%, disk read/write
KB/s, network RX/TX KB/s, inbound connection count — and a nexus CPU pprof if available).

### The headline comparison — nexus hooks off vs on

`hooks-off` is the true bare gateway — the 5 built-in content hooks are disabled
(`HookConfig.enabled=false` → no scan pipeline runs at all). `hooks-on` enables them
so every request is content-scanned — the compliance cost. (This is `HookConfig`,
not `rule_pack_install`, which is only an additive overlay and doesn't gate the
built-ins.) Audit durability is fixed at 100% (`block`) by Ansible for fairness.

> **Vectorscan validity gate (automatic).** Before benchmarking nexus, `setup.sh`
> sends a PII probe and fails the run unless the content comes back **redacted** — a
> nexus binary linked against a `FAT_RUNTIME=ON` libhs silently disables `hs_scan`
> (no error), so content scanning never runs and a hooks-ON number would be
> artificially fast and **invalid**. If it fails, rebuild the binary with
> `FAT_RUNTIME=OFF` and re-sync `artifacts/`. Override with `VERIFY_NEXUS_SCAN=0`
> only if you know your build is correct.

```bash
RUN_ID=off NEXUS_HOOKS=off scripts/bench/bench.sh
RUN_ID=on  NEXUS_HOOKS=on  scripts/bench/bench.sh
COMPARE="off on" scripts/bench/report.sh      # nexus off-vs-on delta table
```

### Reading the results (methodology)

1. **Check generator health FIRST — it's a validity gate.** Each gateway's
   `summary-*.json` has a `generator_health` block; `report.md` surfaces it as a
   per-gateway OK/INVALID verdict. **INVALID** (FD/port exhaustion, generator
   errors, or dropped sink records) means the *load generator*, not the gateway,
   was the bottleneck — those numbers don't count. Raise `ulimit -n` on the
   loadtest box (the boxes already ship `nofile=1048576`) and re-run. Never report
   an INVALID run.
2. **Compare gateways by TTFT, not absolute latency.** Every gateway forwards to
   the *same shared mock*, so the mock's upstream latency is a constant present in
   every gateway's number. It cancels in the gateway-to-gateway (or hooks-off vs
   hooks-on) **TTFT delta** — that delta is the gateway's own overhead. Absolute
   p50/p95/p99 are dominated by the mock and are not a fair cross-gateway metric.
3. **ITL (inter-token latency)** is only meaningful for the streaming profile
   (`PROFILE=stream`); for `nonstream` it is 0.

### Profiling a bottleneck (optional, when a number looks wrong)

- **Gateway side (CPU/heap/GC):** while load is at peak, on the nexus box
  `sudo kill -USR1 $(systemctl show -p MainPID --value nexus-ai-gateway)` → a CPU
  profile lands in
  `/var/log/nexus-pprof/` (armed via `NEXUS_PPROF_*` in `nexus.env`, zero overhead
  until triggered). `monitor.sh` does this automatically and pulls the profile into
  `results/<run>/monitor/`.
- **Generator side (prove the loadtest box isn't the bottleneck):** run the tool
  with `LOADTEST_PPROF_ADDR=127.0.0.1:6066` and
  `go tool pprof http://localhost:6066/debug/pprof/profile`.

### Key knobs (`scripts/bench/bench.env`)

- `GATEWAYS` — which deployed gateways to drive (default `"nexus bifrost"`)
- `STAGES` — load stages `conc:duration,...` (default `50:25s,100:25s,150:25s,200:60s`)
- `PROFILE` — request shape `nonstream` | `stream` (`scripts/bench/profiles/`; ~50KB sized prompt)
- `NEXUS_HOOKS` — `off` | `on`
- `AUTH_nexus=auto` reads the minted virtual key off the box (`/etc/nexus/bench-vk`)

## Smoke check before a run (optional)

```bash
# every gateway must echo the shared-mock id
curl -s http://<mock-priv>:3062/v1/chat/completions   -H 'content-type: application/json' \
  -d '{"model":"mock-gpt-4o","messages":[{"role":"user","content":"ping"}],"max_tokens":8}' | jq .id
# nexus needs the VK:
VK=$(ssh -i <key.pem> ec2-user@<nexus-pub> 'sudo cat /etc/nexus/bench-vk')
curl -s http://<nexus-pub>:3050/v1/chat/completions -H "authorization: Bearer $VK" \
  -H 'content-type: application/json' \
  -d '{"model":"mock-gpt-4o","messages":[{"role":"user","content":"ping"}],"max_tokens":8}' | jq .id
```
Both must return `"chatcmpl-llm-mock"`.

## Rules

- **Never change a box by hand.** Every environment change goes through CloudFormation
  (`cloudformation/`) or an Ansible role (`ansible/roles/`) and must be reproducible
  by re-running. To fix or re-apply: `cd ansible && ansible-playbook -i inventory.ini
  site.yml --limit <host> --tags <role>`. To change ports/SG: edit the template and
  `aws cloudformation update-stack`.
- bench.env holds the only run-local config + credentials; it is gitignored.
