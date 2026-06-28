# Control box — drive the rig from inside the VPC

The **control box** is a small in-VPC machine you SSH into and run the orchestration from
(`aws-cli` + Ansible + the bench scripts), instead of a laptop on a slow/After-hours link.
It is **not** under test and never runs a gateway, so it stays small and uses plain gp3.

| | |
|---|---|
| Instance | `c6i.xlarge` — **4 vCPU / 8 GiB** (`ControlInstanceType`) |
| Disk | **200 GiB** plain gp3, no provisioned IOPS (`ControlVolumeSizeGiB`) |
| Public IP | yes (so you can SSH in) |
| Tag | `Role=control`, Name `<stack>-control` |
| IAM | dedicated **`ControlRole`** (SSM + EC2/CFN reads + start/stop/modify-volume + ssm:SendCommand), attached ONLY to this box — the gateway/mock/loadtest boxes keep their minimal SSM-only role |
| Toggle | `DeployControl` (**default `true`**); part of the stack, so `down.sh` removes it |

It is a CloudFormation resource in `cloudformation/perf-matrix-stack.yaml`, so it is tracked
and torn down with the stack. (Alternatively, `scripts/spin-control-box.sh` launches a
standalone out-of-stack box via `run-instances` — use it to add a control box to a rig
deployed with `DeployControl=false`.)

## Bring it up

It deploys by default with the rig:

```bash
./deploy.sh                      # DEPLOY_CONTROL defaults to true
```

To add one to an already-deployed stack without touching the other boxes, update the
stack flipping only that toggle (all other params kept):

```bash
aws cloudformation update-stack --region <region> --stack-name <stack> \
  --template-body file://cloudformation/perf-matrix-stack.yaml --capabilities CAPABILITY_IAM \
  --parameters ParameterKey=DeployControl,ParameterValue=true \
    $(for p in ProjectName KeyName VpcId SubnetId SecurityGroupId AdminCidr AccessCidr \
        GatewayInstanceType AuxInstanceType ControlInstanceType ControlVolumeSizeGiB \
        VolumeSizeGiB VolumeIops LatestAmiId DeployMock DeployNexus DeployBifrost \
        DeployLoadtest DeployLitellm DeployKong DeployPortkey DeployTensorzero; do \
        printf 'ParameterKey=%s,UsePreviousValue=true ' "$p"; done)
```

Find its public IP any time: `scripts/box.sh state` (or the `ControlPublicIp` stack output).

## Passwordless SSH to the rig boxes

Give the control box its own key and authorize it on every other box. Run this **from any
machine with AWS creds** (it works entirely over SSM — no inbound SSH, no key copied):

```bash
scripts/control-ssh-setup.sh
```

It generates `~ec2-user/.ssh/id_ed25519` on the control box (if absent), appends its public
key to `ec2-user`'s `authorized_keys` on every other box (append-only — the stack `.pem`
still works), and writes an `~/.ssh/config` so from the control box `ssh nexus`, `ssh mock`,
`ssh bifrost`, `ssh loadtest` just work (by private IP, in-VPC).

> Sibling tool: `scripts/push-control-key.sh` does the same via Ansible but must run **on**
> the control box (needs the repo + inventory there). `control-ssh-setup.sh` is the SSM one.

To keep the key across re-provisions, add the printed public key to `deploy.env`:
`BENCH_SSH_PUBLIC_KEYS="ssh-ed25519 AAAA… gw-bench-control"` — the `common` role re-authorizes it.

## One-time setup on the box, then provision

SSH in (`ssh -i ~/.ssh/<key>.pem ec2-user@<ControlPublicIp>`), clone the repo, then:

```bash
cd ~/llm-gateway-benchmark
scripts/control-bootstrap.sh          # installs Ansible collections + writes inventory
cd ansible
ansible all -m ping -o                # connectivity check
ansible-playbook site.yml --limit mock,bifrost,loadtest   # a subset
ansible-playbook site.yml                                 # the whole matrix
```

`control-bootstrap.sh` wraps the two steps that are easy to forget on a fresh box:

1. **`ansible-galaxy collection install -r ansible/requirements.yml`** — without it the
   playbook fails with `ansible.posix.authorized_key: couldn't resolve module/action`.
2. **`scripts/gen-inventory.sh`** — on the control box it auto-detects EC2 (IMDS) and writes
   **private** IPs, and **defaults the SSH key to `~/.ssh/id_ed25519`** (the control box's own
   key), so you do *not* copy the stack `.pem` over. Off-box (laptop) you still pass the `.pem`.

No `aws configure` is needed on the box — `ControlRole` supplies the credentials.

## Swap gateways in one command (`scripts/gateway.sh`)

To test gateways one at a time without keeping all six running, `scripts/gateway.sh` wraps the
whole per-gateway lifecycle — **CFN toggle (`Deploy<Gw>`) + Ansible provision + refreshing the
control box's `inventory.ini` / `host_targets.env` / `~/.ssh/config` + passwordless SSH** — so the
bench scripts work against the box you bring up with no manual IP edits:

```bash
scripts/gateway.sh swap bifrost litellm   # terminate bifrost, create + provision litellm
scripts/gateway.sh down  <gw>             # terminate (frees vCPU + cost)
scripts/gateway.sh up    <gw>             # create + provision
scripts/gateway.sh redeploy <gw>          # re-apply stack + ansible in place (push updates)
scripts/gateway.sh rebuild  <gw>          # terminate + recreate fresh, then provision
```

It reuses `cfn update-stack` (Deploy<Gw> toggled, all other params `UsePreviousValue`),
`control-ssh-setup.sh`, and `gen-inventory.sh` — i.e. it codifies the manual update-stack +
re-bootstrap dance below into one idempotent command. Run it from the control box (or a laptop
with `KEY_FILE` set). See the user-facing flow in
[`CONTROL-BOX-RUNBOOK.md` §6](./CONTROL-BOX-RUNBOOK.md).

## Gotchas this codifies

- **`Connection closed by <ip> port 22` on a JUST-deployed box** → not a security-group /
  CloudFormation problem: you reached sshd (a blocked port would *time out*, not "connection
  closed"). The box is still running **cloud-init** (AL2023 regenerates its SSH host keys and
  restarts sshd during init), so the connection drops. Wait ~1–2 min and retry; confirm with
  SSM `cloud-init status` (→ `done`). Port 22 IS in the template's SG, open to `AdminCidr`.
  (If instead you get a **timeout**, your IP isn't in `AdminCidr` — see "Wrong IP" below.)
- **Wrong IP:** the control box's public IP ≠ your laptop's IP ≠ a gateway's IP, and it
  **changes on stop/start**. Get the current one from `scripts/box.sh state`.
- **`couldn't resolve ansible.posix.authorized_key`** → collections not installed; run
  `control-bootstrap.sh` (or `ansible-galaxy collection install -r ansible/requirements.yml`).
- **`No inventory was parsed`** → `inventory.ini` wasn't generated (e.g. an earlier
  `gen-inventory` failed). Re-run `control-bootstrap.sh`; run `ansible` from the `ansible/`
  dir (so `ansible.cfg`'s `inventory = inventory.ini` applies) or pass `-i ansible/inventory.ini`.
- **`UnauthorizedOperation` on `ec2:DescribeInstances`** → the box predates `ControlRole`;
  re-deploy the stack so the control box picks up the role.
- The control box is **not** in the Ansible inventory (it's the orchestrator, can't SSH to
  itself), so `ansible-playbook site.yml` provisions only the rig boxes — no `--limit` needed.
