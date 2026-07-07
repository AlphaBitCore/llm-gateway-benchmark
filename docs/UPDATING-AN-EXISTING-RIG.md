# Updating an already-deployed rig after pulling new code

You already have the rig deployed and you just `git pull`ed a newer version of this repo. Some
changes apply themselves the next time you run a command; others need an explicit re-apply.
Figure out **which of the three buckets** your changes fall in (by what directory changed) and
run only those steps. All steps are idempotent — re-running is safe.

```bash
git pull                       # on BOTH your laptop and the control box
git log --oneline -- cloudformation ansible artifacts scripts docs | head   # what changed
```

| If these changed… | Bucket | Apply it from | How |
|---|---|---|---|
| `scripts/**`, `docs/**` | 1 — scripts | nothing to apply | just `git pull` |
| `ansible/**`, `artifacts/**` | 2 — provisioning | the **control box** | `ansible-playbook site.yml` |
| `cloudformation/**` | 3 — infra/IAM | your **laptop** (admin creds) | `./deploy.sh` or `update-stack` |

---

## Bucket 1 — bench scripts (`scripts/**`, `docs/**`): nothing to apply

`gateway.sh`, `run-tiers.sh`, `bench/*.sh`, `lib.sh`, `verify-audit.sh` … run directly off the
working tree. A `git pull` on the control box (and your laptop) is all it takes.

## Bucket 2 — provisioning (`ansible/**`, `artifacts/**`): re-provision from the control box

Role logic or our binaries changed (rebuild them from source with `scripts/build-box.sh` → they
land in `artifacts/`; or `GOMEMLIMIT`, the EBS throughput gate, mock config, datastore tuning, …).
Re-run the playbook for the affected boxes —
it's idempotent, so it only changes what drifted, and restarts a service only when its config or
binary actually changed:

```bash
cd ~/llm-gateway-benchmark && git pull
cd ansible
ansible-playbook site.yml                                   # all boxes
# or scope it:  ansible-playbook site.yml --limit mock,nexus,loadtest
# or one role:  ansible-playbook site.yml --tags nexus --limit nexus
```

> A gateway binary in `artifacts/` changed (e.g. a fresh Nexus build)? That's bucket 2 — the role
> copies the new binary and restarts the service. Re-run `--tags <gw> --limit <gw>` (or use
> `scripts/gateway.sh redeploy <gw>`, which does the stack + Ansible re-apply in one shot).

## Bucket 3 — infrastructure (`cloudformation/**`): re-apply from your laptop (admin creds)

Template changes — instance types, volumes, security-group rules, **IAM roles** — must be applied
with the account's **admin credentials** (the same ones you first ran `./deploy.sh` with), **NOT
from the control box**. The control box deliberately has a limited IAM role; it cannot rewrite the
stack's IAM.

```bash
cd <repo>                      # on your laptop, with admin AWS creds for the account
./deploy.sh                    # re-applies the template with your current toggles
```

Prefer a targeted update that changes nothing but the template (all parameters kept as-is):

```bash
STACK=gw-bench; R=us-east-1                 # adjust to your stack/region (+ AWS_PROFILE if needed)
params=(); for k in $(aws cloudformation describe-stacks --region $R --stack-name $STACK \
          --query 'Stacks[0].Parameters[].ParameterKey' --output text); do
  params+=("ParameterKey=$k,UsePreviousValue=true"); done
aws cloudformation update-stack --region $R --stack-name $STACK \
  --template-body file://cloudformation/perf-matrix-stack.yaml --capabilities CAPABILITY_IAM \
  --parameters "${params[@]}"
aws cloudformation wait stack-update-complete --region $R --stack-name $STACK
```

After a CFN update that **adds or removes boxes**, refresh the control box's view of the rig
(private IPs / inventory / passwordless SSH):

```bash
# on the control box
scripts/control-ssh-setup.sh && scripts/control-bootstrap.sh
```

> ⚠️ **A full-template re-apply on a long-lived stack can try to REPLACE running instances —
> and a change set does not always predict it.** A replacement silently destroys a box's
> provisioned state (and any in-flight benchmark). So: **do not full-re-apply a stack whose
> boxes hold state you can't lose (e.g. mid-benchmark).** Prefer per-box `scripts/gateway.sh`
> (`redeploy`/`rebuild` touch only one box) or targeted Ansible. For an unavoidable IAM-only fix
> on such a stack, do it when the boxes are idle/expendable, or run the affected tooling from a
> laptop with admin creds instead (e.g. `gateway.sh` works off-box with `KEY_FILE` set, so the
> control box's IAM never needs upgrading).

---

## Order, when several buckets changed at once

1. **Bucket 3** (laptop): re-apply the template first — it may add/resize boxes the rest depends on.
2. **Refresh the control box** if boxes/IPs changed: `control-ssh-setup.sh` + `control-bootstrap.sh`.
3. **Bucket 2** (control box): `ansible-playbook site.yml` to provision the new/changed software.
4. **Bucket 1**: already live via `git pull`.
