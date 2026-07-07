#!/usr/bin/env bash
# Shared helpers for the benchmark orchestration scripts. Sourced, not run.
# Everything drives the boxes over SSH using the Ansible inventory that
# scripts/gen-inventory.sh generates from the CloudFormation stack — so the
# control machine needs only the SSH key, never a foothold on the boxes.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
INVENTORY="${INVENTORY:-$ROOT/ansible/inventory.ini}"
BENCH_DIR="$ROOT/scripts/bench"

c()  { printf '\033[%sm%s\033[0m' "$1" "$2"; }
inf()  { echo "$(c '1;34' '»') $*"; }
ok()   { echo "$(c '1;32' '✓') $*"; }
warn() { echo "$(c '1;33' '!') $*" >&2; }
die()  { echo "$(c '1;31' '✗') $*" >&2; exit 1; }

[ -f "$INVENTORY" ] || die "inventory not found: $INVENTORY  (run scripts/gen-inventory.sh first)"

# --- inventory parsing (portable awk; no bash-4 assoc arrays) ---------------
# inv_pub  <role>  -> first host line's public IP under [role]
# inv_priv <role>  -> that host's private_ip= value
inv_pub()  { awk -v r="[$1]" '$0==r{f=1;next} /^\[/{f=0} f&&NF{print $1; exit}' "$INVENTORY"; }
inv_priv() { awk -v r="[$1]" '$0==r{f=1;next} /^\[/{f=0} f&&NF{for(i=1;i<=NF;i++)if($i~/^private_ip=/){sub(/^private_ip=/,"",$i);print $i;exit}}' "$INVENTORY"; }
_invvar()  { awk -v k="$1" -F= '$0=="["{next} $1==k{print $2; exit}' "$INVENTORY"; }

SSH_USER="$(_invvar ansible_user)";              SSH_USER="${SSH_USER:-ec2-user}"
SSH_KEY="$(_invvar ansible_ssh_private_key_file)"
[ -n "$SSH_KEY" ] || die "ansible_ssh_private_key_file missing from $INVENTORY"
SSH_KEY="${SSH_KEY/#\~/$HOME}"
# ControlMaster=no/ControlPath=none: never reuse/wedge a shared master — a remote backgrounded
# loadtest holding a multiplexed channel open would hang a later ssh on that master indefinitely.
SSH_OPTS=(-i "$SSH_KEY" -o StrictHostKeyChecking=no -o ConnectTimeout=10 -o BatchMode=yes -o ControlMaster=no -o ControlPath=none)

# on <role> <cmd...>  — run a command on that role's box over SSH
on() {
  local role="$1"; shift
  local host; host="$(inv_pub "$role")"
  [ -n "$host" ] || die "role '$role' not in inventory — is it deployed?"
  ssh "${SSH_OPTS[@]}" "$SSH_USER@$host" "$@"
}

# pull <role> <remote-path> <local-path>
pull() {
  local role="$1" rem="$2" loc="$3"
  local host; host="$(inv_pub "$role")"
  scp "${SSH_OPTS[@]}" "$SSH_USER@$host:$rem" "$loc"
}

# push <role> <local-path> <remote-path>
push() {
  local role="$1" loc="$2" rem="$3"
  local host; host="$(inv_pub "$role")"
  scp "${SSH_OPTS[@]}" "$loc" "$SSH_USER@$host:$rem"
}

# ============================================================================
# Rig constants — fixed facts of THIS benchmark rig. Not env knobs: they only
# change if the CloudFormation/Ansible rig itself changes, so they live in code
# here, not in a config file. (The handful of things you vary per run are the
# "run knobs" below.) Ports/models mirror ansible/group_vars/all.yml.
# ============================================================================
# datastore (host-native PG on each gateway box) — benchpass is the local-rig default, not a secret
PG_DB="gatewaybench"; PG_USER="bench"; PG_PASSWORD="benchpass"
# shared mock upstream
MOCK_MODEL="mock-gpt-4o"; MOCK_PORT="3062"
# per-gateway target map: port · request path · model wrapper (mock echoes any model)
PORT_mock="$MOCK_PORT";   PATH_mock="/v1/chat/completions";              MODEL_mock="$MOCK_MODEL"
PORT_nexus="3050";        PATH_nexus="/v1/chat/completions";             MODEL_nexus="$MOCK_MODEL"
PORT_bifrost="8080";      PATH_bifrost="/v1/chat/completions";           MODEL_bifrost="mock-provider/$MOCK_MODEL"
PORT_litellm="4000";      PATH_litellm="/v1/chat/completions";           MODEL_litellm="$MOCK_MODEL"
PORT_kong="8000";         PATH_kong="/v1/chat/completions";              MODEL_kong="$MOCK_MODEL"
# kong file-log audit trail on disk — the clean stage truncates this between runs so high-RPS
# logging can't fill the disk. MUST match ansible group_vars kong_audit_log_path. (Kong has no
# content-scan axis: ai-prompt-guard is AI Enterprise in the free build — see the kong role.)
KONG_AUDIT_LOG="/var/log/kong/audit.log"
PORT_portkey="8787";      PATH_portkey="/v1/chat/completions";           MODEL_portkey="$MOCK_MODEL"
PORT_tensorzero="3000";   PATH_tensorzero="/openai/v1/chat/completions"; MODEL_tensorzero="tensorzero::model_name::$MOCK_MODEL"
PORT_agentgateway="8090"; PATH_agentgateway="/v1/chat/completions";      MODEL_agentgateway="$MOCK_MODEL"
# auth (mock ignores the key; nexus mints/reads a real VK on the box). litellm now enforces
# a master_key (Ansible group_vars litellm_master_key) — keep these two in sync.
AUTH_nexus="auto"; AUTH_litellm="Bearer sk-benchpass"; AUTH_default="Bearer sk-bench"
# systemd units per gateway (restart order matters for nexus: hub→control-plane→ai-gateway, so the
# gateway re-reads config the hub/cp publish). A bare `$GW` is NOT a unit for nexus — using it made
# gw_restart a silent no-op (nexus never got a clean restart between steps, so a step's memory/backlog
# carried into the next, and OOM-recovery never actually restarted it). Other gateways: unit == role.
gw_services(){ case "$1" in nexus) echo "nexus-hub nexus-control-plane nexus-ai-gateway";; *) echo "$1";; esac; }
# per-request log table each gateway persists (verify-audit counts these); clean truncates CLEAN_TABLES
AUDIT_TABLE_nexus="traffic_event"; AUDIT_TABLE_bifrost="logs"; AUDIT_TABLE_agentgateway="request_logs"
CLEAN_TABLES_nexus="traffic_event,traffic_event_payload,traffic_event_normalized,traffic_event_normalize_skip"
CLEAN_TABLES_bifrost="logs"
# agentgateway request-log store (config.database.url → local PG): async write-behind writer,
# one metadata row per request in request_logs; request_log_payloads stays empty (bodies off).
CLEAN_TABLES_agentgateway="request_logs,request_log_payloads"

# ============================================================================
# Per-gateway durable STORE dispatch (Audit-Endurance Phase A/B). Each gateway's audit lands in a
# different backend — count/clear/fault it the right way. kind:
#   pg         → PostgreSQL on the dedicated <gw>-db box (nexus/bifrost/litellm/agentgateway/kong-cfg…)
#   clickhouse → ClickHouse on tensorzero-db
#   file       → kong's on-disk file-log (metadata only; its PG is CONFIG, not audit)
#   none       → portkey OSS persists nothing (a result, not an omission)
# ============================================================================
store_kind() { case "$1" in
  kong) echo file;; tensorzero) echo clickhouse;; portkey) echo none;;
  mock) echo none;;  # baseline target (loadtest→mock direct) — no gateway, no durable store; completeness is N/A
  nexus|bifrost|litellm|agentgateway) echo pg;; *) echo pg;; esac; }
# durable table (pg/clickhouse). ⚠ VERIFY on pinned versions: bifrost=logs, litellm=LiteLLM_SpendLogs,
# tensorzero ClickHouse inference table = ChatInference.
store_table() { case "$1" in
  litellm) echo "LiteLLM_SpendLogs";; tensorzero) echo "ChatInference";; *) cfg AUDIT_TABLE "$1";; esac; }
# a pg/clickhouse gateway needs a dedicated <gw>-db box; file/none don't.
store_needs_db() { case "$(store_kind "$1")" in pg|clickhouse) return 0;; *) return 1;; esac; }

# store_count <gw> → durably-persisted record count (0 for none).
store_count() { local gw="$1" t; t="$(store_table "$gw")"
  case "$(store_kind "$gw")" in
    pg)         on "${gw}-db" "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -tAc 'SELECT count(*) FROM \"$t\"'" 2>/dev/null | tr -dc '0-9';;
    clickhouse) on "${gw}-db" "clickhouse-client -q 'SELECT count() FROM tensorzero.$t'" 2>/dev/null | tr -dc '0-9';;
    file)       on "$gw" "sudo cat ${KONG_AUDIT_LOG}* 2>/dev/null | wc -l" 2>/dev/null | tr -dc '0-9';;
    none)       echo 0;;
  esac; }
# store_clear <gw> → empty the store for a clean step.
store_clear() { local gw="$1" t; t="$(store_table "$gw")"
  case "$(store_kind "$gw")" in
    pg)         on "${gw}-db" "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -c 'TRUNCATE \"$t\" CASCADE'" >/dev/null 2>&1 || true;;   # CASCADE: nexus's traffic_event has FK-dependents (traffic_event_payload/normalized) — a bare TRUNCATE ERRORs on the FK and (swallowed) left the table to accumulate ACROSS steps. CASCADE clears the graph. No-op extra for standalone tables (bifrost/agentgateway). Table may not exist yet (lazy create) → never fatal.
    clickhouse) on "${gw}-db" "clickhouse-client -q 'TRUNCATE TABLE IF EXISTS tensorzero.$t'" >/dev/null 2>&1 || true;;
    file)       on "$gw" "sudo truncate -s 0 ${KONG_AUDIT_LOG} 2>/dev/null; sudo rm -f ${KONG_AUDIT_LOG}.faulted" >/dev/null 2>&1 || true;;
    none)       : ;;
  esac; }
# store_fault <gw> <dur> → the minute-15 backend outage, per kind (spec §1/§2).
store_fault() { local gw="$1" dur="$2"
  case "$(store_kind "$gw")" in
    pg)         on "${gw}-db" "sudo systemctl stop postgresql"      >/dev/null 2>&1; sleep "$dur"; on "${gw}-db" "sudo systemctl start postgresql"      >/dev/null 2>&1;;
    clickhouse) on "${gw}-db" "sudo systemctl stop clickhouse-server">/dev/null 2>&1; sleep "$dur"; on "${gw}-db" "sudo systemctl start clickhouse-server">/dev/null 2>&1;;
    # file logger: "backend unavailable" = rotate the log away + block the dir for the window (⚠ VERIFY
    # kong reopen:true behavior — it recreates on restore; store_count sums audit.log* incl .faulted).
    file)       on "$gw" "sudo mv ${KONG_AUDIT_LOG} ${KONG_AUDIT_LOG}.faulted 2>/dev/null" >/dev/null 2>&1; sleep "$dur"; on "$gw" "sudo systemctl reload kong 2>/dev/null || true" >/dev/null 2>&1;;
    none)       sleep "$dur";;   # nothing to fault — portkey persists nothing
  esac; }

# output: on the loadtest box / pulled here under the repo (gitignored)
REMOTE_OUT="/var/log/perf-bench"; LOCAL_OUT="results"
# cooldown gate (between rounds): wait until the box is back to baseline
COOLDOWN_SECONDS=45; COOLDOWN_CPU_PCT=15; COOLDOWN_CONN_MAX=2
# always-on rig policy (this is a high-performance, fair rig — these are not toggles):
#   DEEP_CLEAN: every run starts from a verified-empty state (stop services→purge→truncate→restart)
#   the nexus PII/redaction probe always runs before benchmarking (a bad build silently disables it)
#   AUDIT_SETTLE: wait this long after a run for nexus's async audit to flush, then count rows
AUDIT_SETTLE_SECONDS=120

# ============================================================================
# Run knobs — the ONLY things you vary per run. Override inline, e.g.
#   GATEWAY=nexus NEXUS_HOOKS=on scripts/bench/run-tiers.sh
# ============================================================================
GATEWAY="${GATEWAY:-bifrost}"                       # which gateway (one; a space-separated list also works)
STAGES="${STAGES:-50:30s,100:30s,200:30s,400:30s,800:60s}"   # loadtest --stages (closed N:dur / open @rate:dur)
PROFILE="${PROFILE:-nonstream-550}"                 # bench.sh single-profile runs (run-tiers does all 6)
NEXUS_HOOKS="${NEXUS_HOOKS:-off}"                   # nexus only: content scanning off|on
NEXUS_AUDIT_BODIES="${NEXUS_AUDIT_BODIES:-off}"     # nexus only: capture full request+response bodies off|on

# load_env — retained as a no-op so existing call sites keep working. There is no bench.env
# anymore: rig constants + run knobs all live in this file; vary a run inline (GATEWAY=…).
load_env() { return 0; }

# confirm <question> : y/N. Auto-yes when BENCH_ASSUME_YES=1 (so bench.sh can confirm
# ONCE up front and run the sub-scripts non-interactively).
confirm() {
  [ "${BENCH_ASSUME_YES:-0}" = "1" ] && return 0
  local a; read -r -p "$(c '1;33' '?') $1 [y/N] " a </dev/tty || true
  # case-insensitive y/yes, whitespace-tolerant (no ${a,,}: must run on macOS bash 3.2)
  [[ "${a//[[:space:]]/}" =~ ^[Yy]([Ee][Ss])?$ ]]
}

# preflight : establish + SHOW which AWS account/region these inventory targets live
# in, and cross-check that the inventory's hosts actually belong to it — so a stale or
# wrong inventory.ini can't silently send a destructive op (clean.sh TRUNCATE) at the
# wrong environment. AWS profile/region come from deploy.env (or the shell). Read-only.
preflight() {
  [ -f "$ROOT/deploy.env" ] && { set -a; . "$ROOT/deploy.env"; set +a; }
  [ -n "${AWS_PROFILE:-}" ] && export AWS_PROFILE
  local region="${REGION:-${AWS_REGION:-us-east-1}}"
  local acct; acct="$(aws --region "$region" sts get-caller-identity --query Account --output text 2>/dev/null || echo '?')"
  inf "AWS context — profile=${AWS_PROFILE:-default}  region=$region  account=$acct"
  # Can we query EC2 from HERE? The bench boxes' instance role is SSM-only (no
  # ec2:DescribeInstances), so the ownership cross-check only runs where it's allowed
  # (e.g. the control machine). Elsewhere we just show the targets — no false alarm.
  local can_verify=0
  aws --region "$region" ec2 describe-instances --max-items 1 >/dev/null 2>&1 && can_verify=1
  local r priv line="" miss=0
  for r in $GATEWAY; do
    priv="$(inv_priv "$r")"; [ -n "$priv" ] || { warn "  $r: no private_ip in inventory"; miss=1; continue; }
    line="$line  $r=$(inv_pub "$r")($priv)"
    if [ "$can_verify" = 1 ]; then
      aws --region "$region" ec2 describe-instances \
        --filters "Name=private-ip-address,Values=$priv" "Name=instance-state-name,Values=running,stopping,stopped,pending" \
        --query 'Reservations[].Instances[].InstanceId' --output text 2>/dev/null | grep -q . \
        || { warn "  target $r ($priv) NOT found in account $acct / $region"; miss=1; }
    fi
  done
  inf "targets (inventory.ini):$line"
  if [ "$can_verify" = 0 ]; then
    inf "  (ownership cross-check skipped — no ec2:DescribeInstances in this context)"
  elif [ "$miss" != 0 ]; then
    warn "↑ some targets don't belong to $acct/$region — STALE or WRONG inventory? (re-run gen-inventory.sh against the right stack)"
  fi
}

# indirection helper: cfg <PREFIX> <gateway> [default]  -> $PREFIX_<gateway>
cfg() { local v="${1}_${2}"; echo "${!v:-${3:-}}"; }

# the model / port / request-path each gateway expects (from the rig-constants block above)
gw_model() { cfg MODEL "$1" "${MOCK_MODEL:-mock-gpt-4o}"; }
gw_port()  { cfg PORT  "$1"; }
# cfg joins prefix+'_'+gw, so the prefix is bare "PATH" → looks up PATH_<gw>
# (matching the constants above). A trailing-underscore prefix would yield PATH__<gw> and
# silently fall back to the default path — wrong for gateways like TensorZero
# whose path is /openai/v1/chat/completions.
gw_path()  { cfg PATH "$1" "/v1/chat/completions"; }

# resolve the auth bearer for a gateway. "auto" on nexus → mint/read the VK on
# the box; otherwise the literal value (the mock upstream ignores the key, but
# the gateways still require one to be present).
gw_auth() {
  local gw="$1" a; a="$(cfg AUTH "$gw" "${AUTH_default:-Bearer sk-bench}")"
  if [ "$a" = "auto" ]; then
    [ "$gw" = "nexus" ] || die "AUTH_$gw=auto only supported for nexus"
    local vk; vk="$(on nexus 'sudo cat /etc/nexus/bench-vk' 2>/dev/null || true)"
    [ -n "$vk" ] || die "nexus VK not found at /etc/nexus/bench-vk — provision nexus first"
    echo "Bearer $vk"
  else
    echo "$a"
  fi
}
