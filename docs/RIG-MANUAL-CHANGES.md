# Rig manual changes — to fold into Ansible/scripts

Running log of every change made by hand on the perf rig (outside the existing
Ansible) so the next session can codify them. Nexus box = `54.227.204.186`
(private `172.31.0.36`); loadtest box = `44.212.21.114`; bifrost = `3.89.125.35`
(private `172.31.0.149`); mock = `54.167.191.160` (private `172.31.0.98`).

Legend: ✅ already in `ansible/roles/nexus` (verified) · ⚠️ NEW (needs codifying).

## Build (vectorscan + pprof binaries)
- ✅ Prebuilt linux-amd64 binaries are shipped in `artifacts/linux-amd64/`, version
  `loadtest-20260623@<sha>+pprof+vs`. Build recipe (must run with the C++ link flag):
  ```bash
  CGO_LDFLAGS="-lstdc++ -lm" go build -tags vectorscan \
    -ldflags "-X main.buildVersion=$VER" -o out/<svc> ./packages/<svc>/cmd/<svc>/
  ```
  `-lstdc++ -lm` is mandatory: `libhs.a` is static C++ and `#cgo pkg-config: libhs`
  only emits `-lhs`. Build host needs go 1.26+, gcc/g++, libhs (+pkg-config),
  libstdc++. **Whenever the nexus repo gets new commits, rebuild these artifacts
  (or pin `nexus_repo_src` to the artifacts' commit) — binaries ↔ rsync'd schema
  must match or audit insert fails.**
- ✅ Runtime dep `libstdc++` installed by the role; hub binary installed as
  `/usr/local/bin/nexus-nexus-hub` (double-nexus, systemd ExecStart).

## DB / config / TLS (all ✅ in the role, recorded for completeness)
- ✅ `traffic_event.ingress_format` column — created by `prisma db push` from the
  synced schema (the binaries write it; missing column → audit insert fails under
  `AI_GATEWAY_AUDIT_LOSS_MODE=block` → requests stall).
- ✅ Self-signed TLS cert trusted: `cp /etc/nginx/ssl/bench.crt
  /etc/pki/ca-trust/source/anchors/ && update-ca-trust` then restart services.
  Without it the CP's JWKS fetch (`https://<node>/.well-known/jwks.json`, derived
  from `AUTH_SERVER_ISSUER`) fails self-signed verification → every `/api/admin/*`
  returns 401 → browser login bounces back to /login.
- ✅ OAuth client `cp-ui` `redirectUris` includes `https://<node>/auth/callback`.
- ✅ pprof env in `/etc/nexus/nexus.env`: `NEXUS_PPROF_ENABLED=true`,
  `NEXUS_PPROF_DIR=/var/log/nexus-pprof`, `NEXUS_PPROF_CPU_SECONDS=30`; dir created.
  Armed = zero overhead until `kill -USR1 <pid>` triggers a capture.

## Benchmark operational notes (for the loadtest scripts)
- ⚠️ **loadtest "already running" guard must use `pgrep -x loadtest`, NOT
  `pgrep -f /usr/local/bin/loadtest`** — the `-f` form matches the guard's own
  shell (the path string is in its argv) → permanent false-positive abort.
- ⚠️ **Use the profile's own stages for SSE; do not force high concurrency.** The
  stream profiles (`perf-hotpath-stream.json`) ship 50→200 stages. The mock injects
  ~200ms inter-token latency, so each stream is long-lived; forcing 1600 concurrent
  streams overwhelms the run (it crawls / hangs). Non-stream can ramp to 1600 fine.
- `targets.env` on the loadtest box had a placeholder `BIFROST=10.0.1.x:8080` — use
  the real private IPs (bifrost `172.31.0.149:8080`, nexus `172.31.0.36:3050`).
- Bifrost: no VK, model `mock-provider/mock-gpt-4o`. Nexus: `-vk $(sudo cat
  /etc/nexus/bench-vk)`, model `mock-gpt-4o`.

## (rolling) — code optimizations land in the nexus repo, not here
Performance optimizations to make Nexus beat Bifrost are committed to the
`itech-nexus-gateway` repo (the `feature/perf-hotpath-lazy-canonical-audit`
branch) and ship via rebuilt `artifacts/`. They are NOT rig env changes; this doc
only tracks rig/host/script changes. Each rebuild → bump `artifacts/` + re-provision.
