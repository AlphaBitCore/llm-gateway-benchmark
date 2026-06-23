# LLM Gateway Benchmark Matrix — on-demand AWS rig

CloudFormation (infra) + Ansible (host-native install) for a fair, reproducible,
**multi-box** benchmark of 6 LLM gateways against a shared mock upstream.
**On-demand**: deploy to bring up, `delete-stack` to tear down. See
[`ARCHITECTURE.md`](./ARCHITECTURE.md) for the full picture.

## Matrix (5 languages, each isolated on its own box)
| Box | Software | Lang | Port | Datastores |
|---|---|---|---|---|
| mock | nexus-mock-provider (prebuilt) | Go | 3062 | — |
| nexus | Nexus (ai-gw+hub+cp+cp-ui/nginx) | Go | 3050 | PG+Redis+NATS |
| bifrost | Bifrost | Go | 8080 | PG+Redis |
| litellm | LiteLLM | Python | 4000 | PG+Redis |
| kong | Kong AI Gateway (ai-proxy) | Lua | 8000 | PG |
| portkey | Portkey | Node | 8787 | PG+Redis(idle) |
| tensorzero | TensorZero (obs off) | Rust | 3000 | — (ClickHouse-native, disabled) |
| loadtest | Go loadtest + k6 | — | — | — |

## Prerequisites (control machine)
- AWS CLI configured; an EC2 key pair.
- `ansible-core` + collections: `ansible-galaxy collection install ansible.posix community.postgresql`
- Local sources the rig builds from:
  - Nexus + loadtest: `~/workspaces/workspace-nexus/itech-nexus-gateway` (private repo)
  - Mock binary: `~/Downloads/nexus-mock-provider`

## 1. Deploy infra
```bash
aws cloudformation deploy \
  --stack-name nexus-perf-matrix \
  --template-file cloudformation/perf-matrix-stack.yaml \
  --capabilities CAPABILITY_IAM \
  --parameter-overrides KeyName=<your-key> AdminCidr=<your.ip>/32
```
(Defaults: gateways `c6i.4xlarge`, mock+loadtest `c6i.4xlarge`, AL2023 x86. For
Graviton: `GatewayInstanceType=c7g.4xlarge` + the arm64 `LatestAmiId`.)

## 2. Provision (host-native, from control machine)
```bash
scripts/gen-inventory.sh nexus-perf-matrix ~/.ssh/<your-key>.pem <region>
cd ansible
ansible-playbook -i inventory.ini site.yml                 # everything
# or one gateway:  ansible-playbook -i inventory.ini site.yml --tags kong
```
Each role finishes with a **smoke check** asserting the mock signature
(`id == chatcmpl-llm-mock`, prompt echoed, usage 9/1/10) — proof the gateway
actually reaches the mock and not a real provider.

## 3. Run the matrix
```bash
# on the loadtest box (private IPs already wired by gen-inventory):
ssh ec2-user@<loadtest-public-ip> sudo run-matrix.sh
```
Stages `50:25s,100:25s,150:25s,200:60s`. Every run prints a **generator-health
guard** — if it reports port/FD exhaustion or generator-side errors, the result
reflects the generator, not the gateway (re-run; the box is already c6i.4xlarge).

## 4. Tear down (on-demand)
```bash
aws cloudformation delete-stack --stack-name nexus-perf-matrix
```
Nothing persists except the IaC in git. Delete when idle to control cost.

## Fairness & methodology (baked in)
- **All host-native** (no container overhead), each gateway isolated on its own box.
- **Standardized storage**: PostgreSQL + Redis everywhere (TensorZero is the
  documented exception — ClickHouse-native, run with observability off).
- **Same mock + same stages** for all; each gateway addresses the mock per its own
  routing rules — see per-gateway gotchas below.
- **Nexus runs 100% durable audit** (`AI_GATEWAY_AUDIT_LOSS_MODE=block`); when
  comparing RPS, note who persists what (Bifrost default drops ~99% of logs).
- Not directly comparable to competitors' *single-box* published numbers — this is
  a fair head-to-head *between* these gateways (each isolated, shared remote mock).

## Per-gateway gotchas (from the mock's CONFIGURE docs)
- **Bifrost**: no `OPENAI_API_KEY` in env (or `openai/*` routes to real OpenAI);
  call the model as `mock-provider/mock-gpt-4o`.
- **LiteLLM**: `api_base` includes `/v1`; may require a master key on the proxy.
- **Kong**: the **ai-proxy plugin is enabled** (a bare reverse proxy is NOT an AI
  gateway and its RPS is meaningless).
- **Portkey**: routes via request headers (`x-portkey-provider` + custom host).
- **TensorZero**: OpenAI-compatible endpoint at `/openai/v1/chat/completions`.

## "Confirm on first deploy" (honest list)
These use the standard documented method but are confirmed live on first run
(repo/vendor specifics): nexus build tags + `cmd/` paths + seed target + admin-API
auth (`scripts/nexus-configure.sh`); Portkey build entrypoint + header names;
TensorZero gateway bin name + route. Each role's smoke check surfaces any drift.

## Layout
```
cloudformation/perf-matrix-stack.yaml   8 instances, 1 VPC/subnet, ports exposed
ansible/site.yml, group_vars/, roles/   common · datastore · mock · 6 gateways · loadtest
scripts/gen-inventory.sh                 inventory + targets from stack outputs
scripts/nexus-configure.sh               provider/model/VK via admin API
mock-provider/                           (deploy uses ~/Downloads/nexus-mock-provider)
```
