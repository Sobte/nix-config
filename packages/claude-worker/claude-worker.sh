#!/usr/bin/env bash
# claude-worker: wrapper around `claude -p` for per-task session reuse and prompt-cache stability.

# shellcheck shell=bash
# shellcheck disable=SC2016 # jq filters use $vars in single quotes

set -o errexit
set -o nounset
set -o pipefail

prog=claude-worker
state_root=${XDG_STATE_HOME:-$HOME/.local/state}/claude-worker
claude_bin=__CLAUDE_BIN__

# Strip parent Claude Code session env (and Electron's node shim) so child runs stay isolated.
host_vars=(
  CLAUDECODE
  CLAUDE_CODE_SESSION_ID
  CLAUDE_CODE_HOST_SESSION_ID
  CLAUDE_CODE_CHILD_SESSION
  CLAUDE_CODE_SESSION_ATTENDED
  CLAUDE_CODE_MESSAGING_SOCKET
  CLAUDE_CODE_MESSAGING_TOKEN
  CLAUDE_CODE_EXECPATH
  CLAUDE_CODE_DESKTOP_APP_VERSION
  CLAUDE_EFFORT
  CLAUDE_PID
  CLAUDE_AGENT_SDK_VERSION
  CLAUDE_CODE_ENTRYPOINT
  ELECTRON_RUN_AS_NODE
)

say() { printf '%s\n' "$*" >&2; }
die() {
  say "$prog: $*"
  exit 2
}

usage() {
  cat <<'EOF'
Usage:
  claude-worker <task> [options] -- <prompt>
  claude-worker <task> [options]          # read prompt from stdin
  claude-worker --list | --forget <task> | --gc

Options:
  -m, --model <name>   model override (resumes inherit saved value)
  -e, --effort <level> low|medium|high|xhigh|max (resumes inherit saved value)
      --all-tools      keep full built-in tool set (default: Read,Edit,Write,Bash,Grep,Glob)
      --with-mcp       load MCP servers (disabled by default)
      --with-skills    load slash commands/skills (disabled by default)
  -f, --fresh          ignore saved session and start new
      --fork           resume into a new session id
      --ephemeral      do not persist session (5m cache TTL)
      --timeout <s>    kill after N seconds (default: 1800)
  -c, --cd <dir>       working directory
      --config-dir <d> CLAUDE_CONFIG_DIR override
      --safe           use acceptEdits instead of bypassPermissions
      --json           output raw result JSON
      --stream         stream JSONL events
      --dry-run        print resolved command without running
  -q, --quiet          suppress stdout result and stderr summary

Unknown flags (e.g. --max-budget-usd, --add-dir, --tools) are passed to claude.
State: $XDG_STATE_HOME/claude-worker/projects/<hash>/{tasks,ledger.jsonl}
EOF
}

validate_task_name() {
  [ -n "$1" ] || die "missing task name"
  case $1 in
  *[!A-Za-z0-9._-]*) die "task names allow A-Z a-z 0-9 . _ - only" ;;
  esac
}

model=""
effort=""
model_set=0
effort_set=0
timeout_s=${CLAUDE_WORKER_TIMEOUT:-1800}
cwd=$PWD
config_dir=${CLAUDE_CONFIG_DIR:-}
permission=bypassPermissions
out_mode=text
resume=1
fork=0
ephemeral=0
with_mcp=0
with_mcp_set=0
with_skills=0
with_skills_set=0
all_tools=0
all_tools_set=0
custom_tools=0
quiet=0
dry_run=0
action=run
task=""
prompt=""
have_prompt=0
passthru=()

while [ "$#" -gt 0 ]; do
  case $1 in
  --)
    shift
    prompt=$*
    have_prompt=1
    break
    ;;
  -h | --help)
    usage
    exit 0
    ;;
  --version)
    echo "$prog 1.1.0"
    exit 0
    ;;
  -m | --model)
    [ -n "${2:-}" ] || die "$1 needs a value"
    model=$2
    model_set=1
    shift 2
    ;;
  --model=*)
    model=${1#*=}
    [ -n "$model" ] || die "--model needs a value"
    model_set=1
    shift
    ;;
  -e | --effort)
    [ -n "${2:-}" ] || die "$1 needs a value"
    effort=$2
    effort_set=1
    shift 2
    ;;
  --effort=*)
    effort=${1#*=}
    [ -n "$effort" ] || die "--effort needs a value"
    effort_set=1
    shift
    ;;
  --safe)
    permission=acceptEdits
    shift
    ;;
  -f | --fresh | --no-resume)
    resume=0
    shift
    ;;
  --fork)
    fork=1
    shift
    ;;
  --ephemeral)
    ephemeral=1
    shift
    ;;
  --timeout)
    [ -n "${2:-}" ] || die "$1 needs a value"
    timeout_s=$2
    shift 2
    ;;
  --timeout=*)
    timeout_s=${1#*=}
    [ -n "$timeout_s" ] || die "--timeout needs a value"
    shift
    ;;
  -c | --cd)
    [ -n "${2:-}" ] || die "$1 needs a value"
    cwd=$2
    shift 2
    ;;
  --cd=*)
    cwd=${1#*=}
    [ -n "$cwd" ] || die "--cd needs a value"
    shift
    ;;
  --config-dir)
    [ -n "${2:-}" ] || die "$1 needs a value"
    config_dir=$2
    shift 2
    ;;
  --config-dir=*)
    config_dir=${1#*=}
    [ -n "$config_dir" ] || die "--config-dir needs a value"
    shift
    ;;
  --json)
    out_mode=json
    shift
    ;;
  --stream)
    out_mode=stream
    shift
    ;;
  --with-mcp)
    with_mcp=1
    with_mcp_set=1
    shift
    ;;
  --with-skills)
    with_skills=1
    with_skills_set=1
    shift
    ;;
  --all-tools)
    all_tools=1
    all_tools_set=1
    shift
    ;;
  --dry-run)
    dry_run=1
    shift
    ;;
  -q | --quiet)
    quiet=1
    shift
    ;;
  --list)
    action=list
    shift
    ;;
  --forget)
    action=forget
    shift
    ;;
  --gc)
    action=gc
    shift
    ;;
  -*)
    flag=$1
    case $flag in
    --tools | --tools=*) custom_tools=1 ;;
    esac
    passthru+=("$flag")
    shift
    # Forward '--flag value' pairs without consuming a trailing prompt.
    if [ -n "$task" ] && [[ "$flag" != *=* ]] && [ "$#" -gt 0 ] && [ "${1#-}" = "$1" ] && { [ "$#" -gt 1 ] || [ ! -t 0 ]; }; then
      passthru+=("$1")
      shift
    fi
    ;;
  *)
    if [ -z "$task" ]; then
      task=$1
    else
      prompt=${prompt:+$prompt }$1
      have_prompt=1
    fi
    shift
    ;;
  esac
done

[ -d "$cwd" ] || die "no such directory: $cwd"
cwd=$(realpath -- "$cwd")

if root=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null); then
  root=$(realpath -- "$root")
else
  root=$cwd
fi

hash=$(printf '%s' "$root" | sha1sum | cut -c1-12)
project=$state_root/projects/$hash
tasks=$project/tasks
locks=$project/locks
ledger=$project/ledger.jsonl
mkdir -p "$tasks" "$locks"

list_tasks() {
  shopt -s nullglob
  local files=("$tasks"/*.json) f
  if [ "${#files[@]}" -eq 0 ]; then
    echo "no tasks for $root"
    return
  fi
  echo "project: $root"
  printf '%-24s %-20s %-8s %5s %10s  %s\n' TASK MODEL EFFORT RUNS USD UPDATED
  for f in "${files[@]}"; do
    jq -r '[.task, (if (.model // "") != "" then .model elif (.resolved_model // "") != "" then .resolved_model else "-" end), (if (.effort // "") != "" then .effort else "-" end), (.runs // 0), (.total_cost_usd // 0), .updated_at] | join("\u001f")' "$f" |
      while IFS=$'\x1f' read -r t m e r c u; do
        printf '%-24s %-20s %-8s %5s %10.4f  %s\n' "$t" "$m" "$e" "$r" "$c" "$u"
      done
  done
}

case $action in
list)
  list_tasks
  exit 0
  ;;
gc)
  find "$tasks" -maxdepth 1 -type f -name '*.json' -mtime +30 -delete
  exit 0
  ;;
forget)
  [ -n "$task" ] || die "--forget needs a task name"
  validate_task_name "$task"
  rm -f "$tasks/$task.json"
  echo "forgot $task"
  exit 0
  ;;
esac

if [ -z "$task" ]; then
  usage >&2
  die "missing task name"
fi
validate_task_name "$task"
meta=$tasks/$task.json

if [ "$have_prompt" = 0 ] && [ ! -t 0 ]; then
  prompt=$(cat)
  have_prompt=1
fi
[ -n "$prompt" ] || die "empty prompt"

if [ ! -x "$claude_bin" ]; then
  die "claude binary is missing: $claude_bin"
fi

session=""
runs=0
prev_cost=0
created=$(date -u +%FT%TZ)
if [ -f "$meta" ] && [ "$ephemeral" = 0 ] && [ "$resume" = 1 ]; then
  session=$(jq -r '.session_id // ""' "$meta")
  runs=$(jq -r '.runs // 0' "$meta")
  prev_cost=$(jq -r '.total_cost_usd // 0' "$meta")
  created=$(jq -r '.created_at // ""' "$meta")
  created=${created:-$(date -u +%FT%TZ)}
  old_model=$(jq -r '.model // ""' "$meta")
  old_resolved_model=$(jq -r '.resolved_model // ""' "$meta")
  old_effort=$(jq -r '.effort // ""' "$meta")
  old_config=$(jq -r '.config_dir // ""' "$meta")
  old_cwd=$(jq -r '.cwd // ""' "$meta")
  old_all_tools=$(jq -r '.all_tools // 0' "$meta")
  old_with_mcp=$(jq -r '.with_mcp // 0' "$meta")
  old_with_skills=$(jq -r '.with_skills // 0' "$meta")
  old_updated=$(jq -r '.updated_at // ""' "$meta")
  old_ttl=$(jq -r '.cache_ttl_s // 3600' "$meta")

  if [ -n "$session" ]; then
    # Keep prior flags on resume unless overridden.
    if [ "$model_set" = 0 ] && [ -n "$old_model" ]; then
      model=$old_model
    fi
    if [ "$effort_set" = 0 ] && [ -n "$old_effort" ]; then
      effort=$old_effort
    fi
    if [ "$all_tools_set" = 0 ]; then
      all_tools=$old_all_tools
    fi
    if [ "$with_mcp_set" = 0 ]; then
      with_mcp=$old_with_mcp
    fi
    if [ "$with_skills_set" = 0 ]; then
      with_skills=$old_with_skills
    fi

    if [ "$fork" = 0 ]; then
      if [ "$model_set" = 1 ] && [ "$old_model" != "$model" ]; then
        say "$prog: model changed (${old_model:-${old_resolved_model:-default}} -> $model), prompt cache will miss (--fork branches instead)"
      fi
      if [ "$effort_set" = 1 ] && [ "$old_effort" != "$effort" ]; then
        say "$prog: effort changed (${old_effort:-default} -> $effort), prompt cache will miss"
      fi
      if [ "$all_tools_set" = 1 ] && [ "$old_all_tools" != "$all_tools" ]; then
        say "$prog: tool set changed, prompt cache will miss"
      fi
      if [ "$with_mcp_set" = 1 ] && [ "$old_with_mcp" != "$with_mcp" ]; then
        say "$prog: MCP setting changed, prompt cache will miss"
      fi
      if [ "$with_skills_set" = 1 ] && [ "$old_with_skills" != "$with_skills" ]; then
        say "$prog: skills setting changed, prompt cache will miss"
      fi
    fi

    if [ "$old_config" != "$config_dir" ]; then
      say "$prog: config dir changed, saved session is unreachable"
      session=""
      runs=0
      prev_cost=0
    elif [ -n "$old_cwd" ] && [ "$old_cwd" != "$cwd" ]; then
      say "$prog: cwd changed ($old_cwd -> $cwd), claude may not find the saved session"
    fi

    # Warn if the cached prefix has likely expired.
    if [ -n "$session" ] && [ -n "$old_updated" ]; then
      if updated_epoch=$(date -u -d "$old_updated" +%s 2>/dev/null); then
        now_epoch=$(date -u +%s)
        age_s=$((now_epoch - updated_epoch))
        warn_s=$((old_ttl > 300 ? old_ttl - 300 : old_ttl))
        if [ "$age_s" -gt "$warn_s" ]; then
          say "$prog: session is $((age_s / 60))m old (TTL ~$((old_ttl / 60))m), cache likely expired; pass -f/--fresh if starting a new subtask"
        fi
      fi
    fi
  fi
fi

if [ "$ephemeral" = 1 ] || [ "$resume" = 0 ]; then
  session=""
  runs=0
  prev_cost=0
fi

exec 9>"$locks/$task.lock"
flock --nonblock 9 || die "$task is already running"

env_args=()
for v in "${host_vars[@]}"; do
  env_args+=(-u "$v")
done
if [ -n "$config_dir" ]; then
  env_args+=("CLAUDE_CONFIG_DIR=$config_dir")
fi
# Ephemeral sessions cannot be resumed; 5m cache avoids 1h write overhead.
if [ "$ephemeral" = 1 ]; then
  env_args+=("CLAUDE_CODE_PROMPT_CACHE_TTL=5m")
fi

build_cmd() {
  cmd=("$claude_bin" -p)
  if [ -n "$1" ]; then
    cmd+=(--resume "$1")
    if [ "$fork" = 1 ]; then
      cmd+=(--fork-session)
    fi
  fi
  if [ "$permission" = bypassPermissions ]; then
    cmd+=(--dangerously-skip-permissions)
  else
    cmd+=(--permission-mode "$permission" --permission-prompts none)
  fi
  if [ -n "$model" ]; then
    cmd+=(--model "$model")
  fi
  if [ -n "$effort" ]; then
    cmd+=(--effort "$effort")
  fi
  if [ "$out_mode" = stream ]; then
    cmd+=(--output-format stream-json --verbose)
  else
    cmd+=(--output-format json)
  fi
  if [ "$ephemeral" = 1 ]; then
    cmd+=(--no-session-persistence)
  fi
  # Exclude per-cwd/git dynamic sections for cross-dir cache sharing.
  cmd+=(--exclude-dynamic-system-prompt-sections)
  if [ "$with_mcp" = 0 ]; then
    # managed-mcp.json disallows --strict-mcp-config.
    if [ ! -e /etc/claude-code/managed-mcp.json ]; then
      cmd+=(--strict-mcp-config)
    fi
  fi
  if [ "$with_skills" = 0 ]; then
    cmd+=(--disable-slash-commands)
  fi
  # Trim built-in tools unless --all-tools or custom --tools is passed.
  if [ "$all_tools" = 0 ] && [ "$custom_tools" = 0 ]; then
    cmd+=(--tools "Read,Edit,Write,Bash,Grep,Glob")
  fi
  if [ "${#passthru[@]}" -gt 0 ]; then
    cmd+=("${passthru[@]}")
  fi
}

out=$(mktemp)
err=$(mktemp)
trap 'rm -f "$out" "$err"' EXIT

run() {
  set +o errexit
  if [ "$out_mode" = stream ]; then
    (cd "$cwd" && printf '%s\n' "$prompt" | env "${env_args[@]}" timeout --kill-after=10 "$timeout_s" "${cmd[@]}") 2>"$err" | tee "$out"
  else
    (cd "$cwd" && printf '%s\n' "$prompt" | env "${env_args[@]}" timeout --kill-after=10 "$timeout_s" "${cmd[@]}") >"$out" 2>"$err"
  fi
  rc=$?
  set -o errexit
}

build_cmd "$session"

if [ "$dry_run" = 1 ]; then
  echo "cwd:     $cwd"
  echo "project: $root"
  echo "session: ${session:-new}"
  echo "model:   ${model:-<claude default>}"
  echo "effort:  ${effort:-<claude default>}"
  echo "prompt:  ${#prompt} bytes"
  printf 'strip:  '; printf ' %s' "${host_vars[@]}"; echo
  printf 'run:    '; printf ' %q' "${cmd[@]}"; echo
  exit 0
fi

run

# Fall back to a fresh session if the stored one was purged or moved.
if [ "$rc" -ne 0 ] && [ -n "$session" ] && grep -qiE 'no conversation found|session .*not found' "$err" "$out"; then
  say "$prog: saved session is gone, starting a new one"
  session=""
  runs=0
  prev_cost=0
  build_cmd ""
  run
fi

# stream-json emits multiple events; take the final result.
result_json=$(jq -s 'if length == 1 then .[0] else (map(select(.type? == "result")) | last // .[-1]) end' "$out" 2>/dev/null || true)

is_error=true
subtype=""
result=""
err_detail=""
new_session=""
resolved_model=""
cost=0
turns=0
in_tok=0
out_tok=0
cache_read=0
cache_write=0
cache_1h=0
cache_5m=0
dur_ms=0

if [ -n "$result_json" ]; then
  is_error=$(jq -r '.is_error // false' <<<"$result_json")
  subtype=$(jq -r '.subtype // ""' <<<"$result_json")
  result=$(jq -r '.result // ""' <<<"$result_json")
  err_detail=$(jq -r '(.errors // []) | join("; ")' <<<"$result_json")
  new_session=$(jq -r '.session_id // ""' <<<"$result_json")
  resolved_model=$(jq -r '(.modelUsage // {} | keys[0]) // ""' <<<"$result_json")
  cost=$(jq -r '.total_cost_usd // 0' <<<"$result_json")
  turns=$(jq -r '.num_turns // 0' <<<"$result_json")
  in_tok=$(jq -r '.usage.input_tokens // 0' <<<"$result_json")
  out_tok=$(jq -r '.usage.output_tokens // 0' <<<"$result_json")
  cache_read=$(jq -r '.usage.cache_read_input_tokens // 0' <<<"$result_json")
  cache_write=$(jq -r '.usage.cache_creation_input_tokens // 0' <<<"$result_json")
  cache_1h=$(jq -r '.usage.cache_creation.ephemeral_1h_input_tokens // 0' <<<"$result_json")
  cache_5m=$(jq -r '.usage.cache_creation.ephemeral_5m_input_tokens // 0' <<<"$result_json")
  dur_ms=$(jq -r '.duration_ms // 0' <<<"$result_json")
  dur_ms=${dur_ms%%.*}
fi

case $out_mode in
json) printf '%s\n' "$result_json" ;;
stream) ;;
*)
  if [ "$quiet" = 0 ] && [ -n "$result" ]; then
    printf '%s\n' "$result"
  fi
  ;;
esac

if [ "$quiet" = 0 ] && [ "$out_mode" != json ]; then
  if [ -z "$new_session" ]; then
    if [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; then
      say "$prog: killed after ${timeout_s}s (exit $rc)"
    else
      say "$prog: failed (exit $rc)"
    fi
    if [ -s "$err" ]; then
      head -20 "$err" >&2
    fi
  elif [ "$is_error" = true ] && [ -z "$result" ]; then
    say "$prog: error (${subtype:-unknown})${err_detail:+: $err_detail}"
    if [ -s "$err" ]; then
      head -20 "$err" >&2
    fi
  fi
fi

if [ -n "$new_session" ]; then
  cache_ttl_s=3600
  ttl_label="1h"
  if [ "$cache_5m" -gt 0 ] && [ "$cache_1h" -eq 0 ]; then
    cache_ttl_s=300
    ttl_label="5m"
  fi

  jq -cn \
    --arg ts "$(date -u +%FT%TZ)" --arg task "$task" --arg session "$new_session" \
    --arg model "$model" --arg resolved_model "$resolved_model" --arg effort "$effort" \
    --argjson ephemeral "$ephemeral" \
    --argjson cost "$cost" --argjson turns "$turns" \
    --argjson in_tok "$in_tok" --argjson out_tok "$out_tok" \
    --argjson cache_read "$cache_read" --argjson cache_write "$cache_write" \
    --argjson cache_1h "$cache_1h" --argjson cache_5m "$cache_5m" \
    --argjson dur "$dur_ms" --argjson rc "$rc" \
    '{ts:$ts, task:$task, session:$session, model:$model, resolved_model:$resolved_model,
      effort:$effort, ephemeral:($ephemeral == 1), cost:$cost, turns:$turns,
      input_tokens:$in_tok, output_tokens:$out_tok,
      cache_read:$cache_read, cache_write:$cache_write,
      cache_1h:$cache_1h, cache_5m:$cache_5m,
      duration_ms:$dur, exit_code:$rc}' >>"$ledger"

  total=$(jq -nr --argjson prev "$prev_cost" --argjson cur "$cost" '$prev + $cur')

  if [ "$ephemeral" = 0 ]; then
    tmp=$(mktemp "$meta.XXXXXX")
    jq -n \
      --arg task "$task" --arg project "$root" --arg cwd "$cwd" \
      --arg session "$new_session" \
      --arg model "$model" --arg resolved_model "$resolved_model" \
      --arg effort "$effort" --arg mode "$permission" \
      --arg config_dir "$config_dir" --arg created "$created" \
      --arg updated "$(date -u +%FT%TZ)" \
      --argjson all_tools "$all_tools" --argjson with_mcp "$with_mcp" \
      --argjson with_skills "$with_skills" --argjson cache_ttl_s "$cache_ttl_s" \
      --argjson runs "$((runs + 1))" --argjson total "$total" \
      '{task:$task, project:$project, cwd:$cwd, session_id:$session,
        model:$model, resolved_model:$resolved_model, effort:$effort,
        permission_mode:$mode, config_dir:$config_dir,
        all_tools:$all_tools, with_mcp:$with_mcp, with_skills:$with_skills,
        cache_ttl_s:$cache_ttl_s, created_at:$created, updated_at:$updated,
        runs:$runs, total_cost_usd:$total}' >"$tmp"
    mv -f "$tmp" "$meta"
  fi

  if [ "$quiet" = 0 ] && [ "$out_mode" != json ]; then
    say "$(printf '%s: %s turns, $%.4f (session $%.4f), tok %sin/%sout, cache %sr/%sw(%s), %ss, session %s' \
      "$prog" "$turns" "$cost" "$total" "$in_tok" "$out_tok" \
      "$cache_read" "$cache_write" "$ttl_label" \
      "$((dur_ms / 1000))" "${new_session:0:8}")"
  fi
fi

if [ "$rc" -ne 0 ] || [ "$is_error" = true ]; then
  exit 1
fi
