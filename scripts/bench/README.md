# Benchmark orchestration scripts

Repeatable load-test orchestration driven entirely from the control machine over
SSH, using the Ansible inventory that `scripts/gen-inventory.sh` generates from
the CloudFormation stack. No state is kept on the boxes beyond what these scripts
set; re-running reproduces a run.

## Setup

```bash
cp scripts/bench/bench.env.example scripts/bench/bench.env   # edit knobs + creds
# inventory must exist (scripts/gen-inventory.sh <stack> <key.pem> [region])
```

## One cycle

```bash
scripts/bench/bench.sh          # clean → setup → restart → run (+monitor) → report
```

Or step by step (each is independently re-runnable):

| script | what it does |
|--------|--------------|
| `clean.sh`   | TRUNCATE per-gateway traffic tables + FLUSH Redis (zero state) |
| `setup.sh`   | apply experiment knobs — nexus hooks on/off (`rule_pack_install.enabled` + gateway reload) |
| `restart.sh` | restart each gateway service (cold process, no carried-over pools/heap/cache) |
| `run.sh`     | drive the load generator at each gateway's **private** IP with the chosen profile + stages |
| `monitor.sh` | sample server-side CPU%/loadavg per box during the run; pull nexus CPU pprof |
| `report.sh`  | pull results, render `results/<run>/report.md` (per-stage RPS + ok% + p50/p95/p99) |

## Hooks-off vs hooks-on (the headline comparison)

```bash
RUN_ID=off NEXUS_HOOKS=off scripts/bench/bench.sh
RUN_ID=on  NEXUS_HOOKS=on  scripts/bench/bench.sh
COMPARE="off on" scripts/bench/report.sh
```

`hooks-off` is the clean hot path (no compliance rule packs active); `hooks-on`
runs the seeded packs — the compliance cost customers pay. Audit durability is
fixed at 100% (`block`) by the Ansible role for a fair comparison.

## Knobs (`bench.env`)

- `GATEWAYS` — which deployed gateways to drive
- `STAGES` — `conc:duration,...` load stages
- `PROFILE` — request shape: `nonstream` | `stream` (see `profiles/`)
- `NEXUS_HOOKS` — `off` | `on`
- per-gateway `PORT_*` / `PATH_*` / `MODEL_*` / `AUTH_*` (rig defaults already set;
  `AUTH_nexus=auto` reads the minted virtual key off the box)

Results land under `results/<run-id>/` (gitignored). The loadtest tool's console
table is the authoritative client-side measurement; `monitor/` holds the
server-side resource picture.
