# LLM Gateway Benchmark Rig

An on-demand AWS rig that benchmarks LLM gateways head-to-head, host-native, against
a shared mock upstream. **CloudFormation** provisions the infra; **Ansible** installs
and tunes each box; **shell scripts** orchestrate the load tests. See
[`ARCHITECTURE.md`](./ARCHITECTURE.md) for the topology and [`README.md`](./README.md)
for the quickstart.

## What this is

- A **multi-box** matrix: each gateway (Nexus, Bifrost, LiteLLM, Kong, Portkey,
  TensorZero, agentgateway) runs **isolated on its own EC2 box**, all in one subnet, all forwarding
  to a single **shared mock provider** (`id == chatcmpl-mock`). Plus a load-
  generator box running the project's own Go `loadtest` (the only load tool).
- **Host-native, no containers** — every service is a package/binary + systemd unit
  (or `kong start`). Datastores (PostgreSQL/Redis/NATS) are host-native too.
- **On-demand** — `./deploy.sh` brings it up, `./down.sh` tears it down. Nothing
  persists but the IaC in git. Stop boxes when idle to control cost.

## Repo structure

```
cloudformation/   perf-matrix-stack.yaml (8 benchmark boxes + optional control box, SG, IAM) · network-stack · validate-stack
ansible/          site.yml + group_vars + roles/: common · datastore · mock · loadtest
                  · 7 gateway roles (nexus/bifrost/litellm/kong/portkey/tensorzero/agentgateway)
deploy.sh · down.sh   (repo root: bring up / tear down)
scripts/          build-box.sh (from-source builder) · gen-inventory.sh · box.sh · boxes.sh · nexus-configure.sh · nexus-auth.sh
scripts/bench/    load-test orchestration suite (clean/setup/restart/health/cooldown/run/monitor/verify-audit/report)
artifacts/        our bins (nexus ×3 + mock + loadtest) + cp-ui zip + db-migrate — built from source by build-box.sh (gitignored) · agentgateway bin + vectorscan/libhs.a cache (committed)
docs/             LOADTEST-RUNBOOK.md (how to run + read results)
```

## Workflow

```
deploy (CFN) → build-box (from source) → gen-inventory → provision (Ansible) → smoke-verify → load-test → tear down / stop
```

```bash
./deploy.sh                                              # CFN: bring up the boxes (build-box borrows their subnet/SG/AMI)
scripts/build-box.sh                                     # throwaway builder → our bins into artifacts/ (needs the stack up; once, before first provision)
scripts/gen-inventory.sh <stack> <key.pem> <region>      # inventory from stack outputs
cd ansible && ansible-playbook -i inventory.ini site.yml # host-native install + per-role smoke
GATEWAY=bifrost scripts/bench/run-tiers.sh               # benchmark a gateway (all tiers)
```

`build-box.sh` spins a throwaway EC2 builder, compiles our binaries (nexus ×3 + cp-ui + mock +
loadtest) from pinned commits, self-terminates, and populates `artifacts/` (gitignored). It runs
**after `deploy.sh`**: it discovers the builder's subnet/SG/AMI from the stack's running boxes, so
`STACK` must be set (in `deploy.env`) and the stack already up. Run it **once before the first
`ansible-playbook`**; skip it on re-provisions where `artifacts/` is already populated. It links a
cached `artifacts/vectorscan/libhs.a` (fast) or compiles libhs once and caches it. Source defaults to
the public AlphaBitCore repos; override `NEXUS_REPO`/`MOCK_REPO`/`LOADTEST_REPO` (+ their `*_REF`, and
`ssh-add` a key first for a private `git@` repo) to build from a private fork (e.g. `itechchoice/abc-nexus-gateway`).

Each gateway role ends with a smoke check asserting it reaches the shared mock.
`docs/LOADTEST-RUNBOOK.md` covers running the benchmark and reading the report
(generator-health validity gate, TTFT-delta comparison).

## Binding rules

- **All environment changes go through CloudFormation / Ansible / committed scripts —
  never a manual one-off on a box.** A fix must be reproducible by re-running. Editing
  a template needs `aws cloudformation deploy`/`update-stack` to apply; editing a role
  needs `ansible-playbook` to apply. Diagnosing over SSH (read-only) is fine; fixing by
  hand is not. Ansible roles must be **idempotent** (re-runnable, guarded with
  `creates:`/`changed_when`).
- **Secrets are never committed.** No real `.env`, key, password, or token in git.
  `.env`/credentials/inventory/`*.pem` are gitignored; only `*.example` templates and
  the clearly-labelled local-rig default (`benchpass`) live in the repo. The benchmark
  has no config file — run knobs are inline env vars (see `scripts/bench/README.md`).
- **Host-native only.** No Docker; each service is a package/binary + systemd unit.
- **Built from source, not committed.** Our binaries (Nexus ×3 with Vectorscan, cp-ui, mock,
  loadtest) are compiled from **pinned commits** by `scripts/build-box.sh` on a throwaway builder,
  landing in `artifacts/` (gitignored, recorded in `artifacts/SOURCE.lock`) — so nothing goes stale
  in git. Roles still only **copy** from `artifacts/` — they never compile on-box. The committed
  exceptions are `artifacts/linux-amd64/agentgateway` (a pinned third-party Rust release, not built
  here) and `artifacts/vectorscan/libhs.a` (a build-once libhs cache — FAT_RUNTIME=OFF, AVX512VBMI,
  tied to the c6i target; see its README — that `build-box.sh` links instead of recompiling each run).
- **Fairness is the point.** Same OS/instance/tuning, same mock, same load stages;
  standardized PostgreSQL+Redis where applicable. Document any per-gateway exception
  (e.g. TensorZero observability off) honestly rather than hiding it.
- **Cost discipline.** Run one gateway at a time when possible (`scripts/box.sh
  start/stop <role>`); only the shared mock + the box under test need to be up. Public
  IPs change on stop/start → re-run `gen-inventory.sh` after starting.

## Tech stack

AWS (CloudFormation, EC2 Amazon Linux 2023, IAM); Ansible (`ansible.posix`,
`community.postgresql`); host-native PostgreSQL + Redis + NATS; the seven gateways in
Go / Python / Lua / Node / Rust; the project's own Go `loadtest` as the only generator. Control machine
needs the AWS CLI, an EC2 key pair, and `ansible-core`.

## Conventions

- One Ansible role per box/concern; `site.yml` maps roles to host groups via tags
  (`--tags <role> --limit <host>` to target one). Per-gateway ports/models live in
  `group_vars/all.yml` (Ansible) and `scripts/bench/lib.sh` (the benchmark's hardcoded
  rig constants); the benchmark's per-run knobs are inline env vars.
- Gateway-specific install quirks are solved in that gateway's role with a comment
  citing the symptom (e.g. why Kong needs a placeholder Service, why LiteLLM uses a
  python3.11 venv) — so the next reader knows *why*.
- English only in committed artifacts (code, comments, docs, commit messages).
- Never auto-commit; when work is done, summarize and ask before `git commit`.
