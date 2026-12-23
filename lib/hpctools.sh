#!/usr/bin/env bash

# Slurm and process helpers. Source from ~/.bashrc:
#   source "$TK_ROOT/lib/hpctools.sh"
#
# Every function is safe to call from an interactive shell (no `exit`, no
# shell options changed) and from the tk-* wrappers (which run `set -euo pipefail`).
# Run `hpchelp` for the list.

# Node name prefix: "nodeinfo 7" -> node07. Set TK_NODE_PREFIX in etc/site.conf.
USER="${USER:-$(id -un)}"
[[ -n "${TK_ROOT:-}" && -f "$TK_ROOT/etc/site.conf" ]] && source "$TK_ROOT/etc/site.conf"
: "${TK_NODE_PREFIX:=node}"

hpc_die() { echo "error: $*" >&2; return 1; }
hpc_have() { command -v "$1" >/dev/null 2>&1; }
hpc_need() { hpc_have "$1" || { hpc_die "required command not found: $1"; return 1; }; }
hpc_user() { printf '%s\n' "${HPC_USER:-${USER:-$(id -un)}}"; }
hpc_uid() { id -u "${HPC_USER:-${USER:-$(id -un)}}" 2>/dev/null || id -u; }

# Option parsing helper: `--flag` with its value missing used to crash on
# `shift 2`. Usage inside a case arm:  hpc_optarg "$@" || return 1
hpc_optarg() {
  [[ $# -ge 2 && -n "$2" && "$2" != --* ]] || { hpc_die "$1 needs a value"; return 1; }
}

hpc_age_to_seconds() {
  local age="${1:-0}" days=0 hours=0 mins=0 secs=0 rest
  local -a parts
  [[ "$age" =~ ^[0-9:-]+$ ]] || { printf '0\n'; return 0; }
  if [[ "$age" == *-* ]]; then days="${age%%-*}"; rest="${age#*-}"; else rest="$age"; fi
  IFS=: read -r -a parts <<<"$rest"
  case "${#parts[@]}" in
    0) ;;
    1) secs="${parts[0]}" ;;
    2) mins="${parts[0]}"; secs="${parts[1]}" ;;
    *) hours="${parts[0]}"; mins="${parts[1]}"; secs="${parts[2]}" ;;
  esac
  printf '%s\n' $((10#${days:-0} * 86400 + 10#${hours:-0} * 3600 + 10#${mins:-0} * 60 + 10#${secs:-0}))
}

_node_tokens() {
  local token digit i
  for token in "$@"; do
    if [[ "$token" =~ ^${TK_NODE_PREFIX}[0-9]+$ ]]; then
      printf '%s\n' "$token"
    elif [[ "$token" =~ ^[0-9]$ ]]; then
      printf '%s%02d\n' "$TK_NODE_PREFIX" "$token"
    elif [[ "$token" =~ ^[1-9][0-9]*$ && ${#token} -le 8 ]]; then
      for ((i=0; i<${#token}; i++)); do
        digit="${token:i:1}"
        [[ "$digit" == "0" ]] && continue
        printf '%s%02d\n' "$TK_NODE_PREFIX" "$digit"
      done
    else
      printf '%s\n' "$token"
    fi
  done
}

# Most recent job of the current user (used when a JOBID is left out).
_hpc_last_jobid() {
  local id
  id="$(squeue -h -u "$(hpc_user)" -o '%i' --sort=-V 2>/dev/null | head -n1 || true)"
  if [[ -z "$id" ]] && hpc_have sacct; then
    id="$(sacct -X -n -P -u "$(hpc_user)" -S now-7days -o JobID 2>/dev/null | tail -n1 || true)"
  fi
  id="${id%%_\[*}"   # pending array "123_[1-8]" -> "123"
  [[ -n "$id" ]] || { hpc_die "no recent jobs found; pass a JOBID"; return 1; }
  printf '%s\n' "$id"
}

# ---------------------------------------------------------------- nodes

nodestats() {
  local only_free=0 partition=""
  while (($#)); do
    case "$1" in
      --help|-h) echo "Usage: nodestats [--free] [--partition PARTITION]"; return 0 ;;
      --free|-f) only_free=1; shift ;;
      --partition|-p) hpc_optarg "$@" || return 1; partition="$2"; shift 2 ;;
      *) hpc_die "unknown option: $1"; return 1 ;;
    esac
  done
  hpc_need sinfo || return 1
  local args=(-N -h -o '%N|%t|%C|%m|%e|%P|%G|%f')
  [[ -n "$partition" ]] && args=(-p "$partition" "${args[@]}")
  printf '%-10s %-8s %-17s %-8s %-12s %-12s %-20s %-20s %s\n' NODE STATE 'CPU(A/I/O/T)' FREECPU 'MEM(MB)' 'FREE(MB)' PARTITIONS GRES FEATURES
  sinfo "${args[@]}" | awk -F'|' -v only_free="$only_free" '{split($3,cpu,"/"); free=cpu[2]+0; if (!only_free || free>0) printf "%-10s %-8s %-17s %-8s %-12s %-12s %-20s %-20s %s\n", $1,$2,$3,free,$4,$5,$6,$7,$8}'
}

nodefree() { nodestats --free "$@"; }

bestnode() {
  nodestats --free "$@" | awk 'NR > 1 && $4+0 > 0 {print}' | sort -k4,4nr | awk 'NR == 1 {print; found=1} END {if (!found) print "No nodes with idle CPUs found."}'
}

nodeinfo() {
  [[ "${1:-}" == "--help" || "${1:-}" == "-h" || $# -eq 0 ]] && { echo "Usage: nodeinfo 1 | nodeinfo 123 | nodeinfo node07"; return $(( $# == 0 )); }
  hpc_need scontrol || return 1
  local node
  _node_tokens "$@" | while read -r node; do
    [[ -z "$node" ]] && continue
    echo "== $node =="
    scontrol show node "$node"
  done
}
nodeinfor() { nodeinfo "$@"; }

nodehealth() {
  [[ $# -eq 0 || "$1" == "--help" || "$1" == "-h" ]] && { echo "Usage: nodehealth 7 | nodehealth node07 [node08 ...]"; return $(( $# == 0 )); }
  local n
  while read -r n; do
    [[ -z "$n" ]] && continue
    echo "== $n =="
    # BatchMode: never sit at a password prompt. ConnectTimeout: never hang on a dead node.
    ssh -o BatchMode=yes -o ConnectTimeout=5 "$n" \
      "echo LOAD:; uptime; echo; echo MEMORY:; free -h; echo; echo USERS:; who" </dev/null \
      || echo "  (could not reach $n)"
    echo
  done < <(_node_tokens "$@")
}

# ---------------------------------------------------------------- jobs

myqueue() {
  local watch=0 interval=30
  local -a extra=()
  while (($#)); do
    case "$1" in
      --help|-h)
        echo "Usage: myqueue [--watch [SECONDS]] [extra squeue args, e.g. -t PD]"
        echo "  Your jobs with state, elapsed/limit, CPUs and pending reason."
        echo "  --watch refreshes every SECONDS (default 30); Ctrl-C to stop."
        return 0 ;;
      --watch|-w)
        watch=1; shift
        if [[ "${1:-}" =~ ^[0-9]+$ ]]; then interval="$1"; shift; fi ;;
      *) extra+=("$1"); shift ;;
    esac
  done
  hpc_need squeue || return 1
  if (( watch )); then
    while :; do
      clear
      printf 'myqueue  every %ss  %s   (Ctrl-C to stop)\n\n' "$interval" "$(date '+%H:%M:%S')"
      _hpc_queue_once "${extra[@]}" || return 1
      sleep "$interval" || return 0
    done
  else
    _hpc_queue_once "${extra[@]}"
  fi
}

_hpc_queue_once() {
  local user rows
  user="$(hpc_user)"
  rows="$(squeue -h -u "$user" -o '%.18i|%.9T|%.10M|%.10l|%.4C|%.12P|%.30j|%R' "$@" 2>&1)" || { echo "$rows" >&2; return 1; }
  if [[ -z "$rows" ]]; then
    echo "No jobs in the queue for $user.  (recentjobs shows what already finished)"
    return 0
  fi
  printf '%18s %9s %10s %10s %4s %12s %30s %s\n' JOBID STATE ELAPSED LIMIT CPUS PARTITION NAME 'NODES/REASON'
  awk -F'|' '
    { printf "%s %s %s %s %s %s %s %s\n", $1, $2, $3, $4, $5, $6, $7, $8
      s=$2; gsub(/ /, "", s); n[s]++ }
    END { printf "\n%d running, %d pending.  whyjob JOBID explains a pending reason; joblog JOBID shows output.\n", n["RUNNING"], n["PENDING"] }' <<<"$rows"
}

# Explain why a job is pending, in plain words.
whyjob() {
  [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]] && { echo "Usage: whyjob [JOBID ...]   (default: your most recent job)"; return 0; }
  hpc_need squeue || return 1
  local -a ids=("$@")
  local id line state reason start name last
  if ((${#ids[@]} == 0)); then last="$(_hpc_last_jobid)" || return 1; ids=("$last"); fi

  for id in "${ids[@]}"; do
    # squeue exits non-zero for IDs that already left the queue; that is not an error here
    line="$(squeue -h -j "$id" -o '%T|%r|%S|%j' 2>/dev/null | sort -u | head -n1 || true)"
    if [[ -z "$line" ]]; then
      echo "== $id: not in the queue any more"
      if hpc_have sacct; then
        sacct -X -j "$id" -o JobID,JobName%24,State,ExitCode,Elapsed 2>/dev/null | head -n 12 || true
        echo "   output: joblog $id    usage: jobeff $id"
      fi
      continue
    fi
    IFS='|' read -r state reason start name <<<"$line"
    echo "== $id ($name): $state${reason:+, reason: $reason}"
    if [[ "$state" != PENDING ]]; then
      echo "   Not pending. joblog $id shows its output."
      continue
    fi
    [[ -n "$start" && "$start" != "N/A" ]] && echo "   Slurm's estimated start: $start (a rough guess, often pessimistic)"
    case "$reason" in
      None)
        echo "   Just submitted; the scheduler has not looked at it yet. Check again in a minute." ;;
      Priority)
        echo "   Other jobs are ahead of you in line. Nothing is wrong; it starts when they do." ;;
      Resources)
        echo "   You are next, but not enough CPUs/memory are free yet."
        echo "   A smaller --mem, --cpus-per-task or --time can let it start sooner (see: nodefree)." ;;
      AssocMaxWallDurationPerJobLimit|PartitionTimeLimit|QOSMaxWallDurationPerJobLimit)
        echo "   --time is longer than your account/partition allows. This will NEVER start."
        echo "   Use the right --account, or lower the limit:  scontrol update job=$id TimeLimit=1-00:00:00"
        echo "   Your limits:  sacctmgr show assoc user=\$USER format=account,partition,qos,maxwall" ;;
      DependencyNeverSatisfied)
        echo "   The job it depends on failed, so this will NEVER start. Cancel it:  scancel $id" ;;
      Dependency)
        echo "   Waiting for the job it depends on to finish." ;;
      ReqNodeNotAvail*|NodeDown)
        echo "   A node it needs is down, drained or reserved."
        echo "   Remove any --nodelist/-w, or see which nodes are out:  sinfo -R" ;;
      BadConstraints|*Constraint*)
        echo "   No node can satisfy the request (too many CPUs/too much memory, or an unknown --constraint)."
        echo "   Compare with:  nodestats" ;;
      JobHeldUser)
        echo "   You put it on hold. Release it:  scontrol release $id" ;;
      JobHeldAdmin)
        echo "   An admin is holding it. Ask them why." ;;
      BeginTime)
        echo "   It was submitted with --begin and is waiting for that time." ;;
      PartitionDown|PartitionInactive)
        echo "   The partition is down. Use another partition or ask the admins." ;;
      InvalidAccount|InvalidQOS)
        echo "   Wrong --account or --qos for your user. Check:  sacctmgr show assoc user=\$USER" ;;
      *requeued*)
        echo "   It failed to launch on a node and was held. Read the log, then:  scontrol release $id" ;;
      Assoc*|QOS*|*PerUser*)
        echo "   You hit a usage cap ($reason). It starts when your other jobs finish."
        echo "   For job arrays, throttle with --array=1-100%10 so one array does not use the whole cap." ;;
      *)
        echo "   No canned explanation for '$reason'. See: man squeue (JOB REASON CODES)." ;;
    esac
  done
}

# Expand Slurm filename patterns (%j %J %A %a %x %u %%) for one job.
_hpc_expand_pattern() {
  local p="$1" jobid="$2" arrjob="$3" task="$4" name="$5" user="$6"
  [[ -n "$arrjob" && "$arrjob" != "0" ]] || arrjob="$jobid"
  [[ -n "$task" && "$task" != "N/A" ]] || task="4294967294"
  p="${p//%%/$'\x01'}"
  p="${p//%j/$jobid}"; p="${p//%J/$jobid}"
  p="${p//%A/$arrjob}"; p="${p//%a/$task}"
  p="${p//%x/$name}"; p="${p//%u/$user}"
  printf '%s\n' "${p//$'\x01'/%}"
}

# Print the log path(s) of a job, one per line. $2 = StdOut or StdErr.
_hpc_job_logpaths() {
  local id="$1" field="$2" line path jobid arrjob task name user found=""
  local re_path="(^| )${field}=([^ ]+)" re_user='UserId=([^(]+)'
  if hpc_have scontrol; then
    found="$(
      while IFS= read -r line; do
        [[ "$line" =~ $re_path ]] || continue
        path="${BASH_REMATCH[2]}"
        jobid=""; arrjob=""; task=""; name=""; user=""
        [[ "$line" =~ JobId=([0-9]+) ]] && jobid="${BASH_REMATCH[1]}"
        [[ "$line" =~ ArrayJobId=([0-9]+) ]] && arrjob="${BASH_REMATCH[1]}"
        [[ "$line" =~ ArrayTaskId=([0-9]+) ]] && task="${BASH_REMATCH[1]}"
        [[ "$line" =~ JobName=([^ ]+) ]] && name="${BASH_REMATCH[1]}"
        [[ "$line" =~ $re_user ]] && user="${BASH_REMATCH[1]}"
        _hpc_expand_pattern "$path" "$jobid" "$arrjob" "$task" "$name" "$user"
      done < <(scontrol show job -o "$id" 2>/dev/null) | awk '!seen[$0]++'
    )"
  fi
  if [[ -n "$found" ]]; then printf '%s\n' "$found"; return 0; fi

  # Job already purged from the controller: look for its log files in its work dir.
  hpc_have sacct || return 1
  local workdir want
  workdir="$(sacct -X -n -P -j "$id" -o WorkDir 2>/dev/null | head -n1 || true)"
  [[ -n "$workdir" && -d "$workdir" ]] || return 1
  want='\.(out|log)$'; [[ "$field" == StdErr ]] && want='\.err$'
  find "$workdir" -maxdepth 3 -type f -name "*${id%%.*}*" 2>/dev/null | grep -E "$want" | sort
}

# Show (or follow) the output of a job.
joblog() {
  local follow=0 field=StdOut lines=40 id=""
  while (($#)); do
    case "$1" in
      --help|-h)
        echo "Usage: joblog [JOBID[_TASK]] [-f] [-e] [-n LINES]"
        echo "  Finds the job's log file and shows the end of it. Default: your most recent job."
        echo "  -f follow while it runs   -e stderr instead of stdout   -n lines (default 40)"
        echo "  For arrays, 12345_3 is task 3; 12345 alone lists every task's log and shows the newest."
        return 0 ;;
      -f|--follow) follow=1; shift ;;
      -e|--err) field=StdErr; shift ;;
      -n|--lines) hpc_optarg "$@" || return 1; lines="$2"; shift 2 ;;
      -*) hpc_die "unknown option: $1"; return 1 ;;
      *) id="$1"; shift ;;
    esac
  done
  [[ -n "$id" ]] || { id="$(_hpc_last_jobid)" || return 1; }

  local -a paths=() existing=()
  local p
  mapfile -t paths < <(_hpc_job_logpaths "$id" "$field")
  ((${#paths[@]})) || { hpc_die "no ${field#Std} log found for job $id"; return 1; }
  for p in "${paths[@]}"; do [[ -f "$p" ]] && existing+=("$p"); done
  if ((${#existing[@]} == 0)); then
    echo "Log file does not exist (yet): ${paths[0]}"
    echo "If the job is still pending that is normal. If it already ran, the log directory"
    echo "probably did not exist at submit time - Slurm does not create it (submitjob does)."
    return 1
  fi
  if ((${#existing[@]} > 1)); then
    echo "${#existing[@]} log files for $id (showing the newest; pass JOBID_TASK for one task):"
    printf '  %s\n' "${existing[@]:0:20}"
    ((${#existing[@]} > 20)) && echo "  ..."
    p="$(ls -t -- "${existing[@]}" | head -n1)"
  else
    p="${existing[0]}"
  fi
  echo "==> $p <=="
  if (( follow )); then tail -n "$lines" -f -- "$p"; else tail -n "$lines" -- "$p"; fi
}

# How much of what you asked for did the job actually use?
jobeff() {
  [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]] && {
    echo "Usage: jobeff [JOBID ...]   (default: your most recent job)"
    echo "  CPU and memory actually used vs requested, per job / array task, with a sizing tip."
    return 0; }
  hpc_need sacct || return 1
  local -a ids=("$@")
  local id last
  if ((${#ids[@]} == 0)); then last="$(_hpc_last_jobid)" || return 1; ids=("$last"); fi
  for id in "${ids[@]}"; do
    sacct -j "$id" -n -P -o JobID,State,Elapsed,TotalCPU,AllocCPUS,ReqMem,MaxRSS 2>/dev/null | awk -F'|' -v want="$id" '
      function secs(t,  d, a, n) { d = 0; if (t ~ /-/) { split(t, a, "-"); d = a[1]; t = a[2] }
        n = split(t, a, ":")
        if (n == 3) return d*86400 + a[1]*3600 + a[2]*60 + a[3]
        if (n == 2) return d*86400 + a[1]*60 + a[2]
        return d*86400 + a[1] }
      function mb(v,  u, x) { if (v == "") return 0; x = v + 0; u = v; gsub(/[0-9.]/, "", u); u = substr(u, 1, 1)
        if (u == "K") return x/1024; if (u == "G") return x*1024; if (u == "T") return x*1048576
        if (u == "M") return x; return x/1048576 }
      function human(m) { return (m >= 1024) ? sprintf("%.1fG", m/1024) : sprintf("%.0fM", m) }
      function hms(s) { return sprintf("%d:%02d:%02d", int(s/3600), int((s%3600)/60), s%60) }
      {
        base = $1; sub(/\..*/, "", base)
        if ($1 == base) {
          if (!(base in state)) order[++n] = base
          split($2, s, " "); state[base] = s[1]; el[base] = secs($3); cpu[base] = secs($4); ncpu[base] = $5 + 0
          req[base] = mb($6); if ($6 ~ /c$/) req[base] *= ncpu[base]
        }
        m = mb($7); if (m > rss[base]) rss[base] = m
      }
      END {
        if (!n) { printf "== %s: no accounting data (wrong ID, or not started yet)\n", want; exit }
        printf "== %s\n%-18s %-14s %10s %5s %6s %8s %8s %6s\n", want, "JOBID", "STATE", "ELAPSED", "CPUS", "CPU%", "REQMEM", "MAXRSS", "MEM%"
        for (i = 1; i <= n; i++) {
          b = order[i]
          ce = (el[b] > 0 && ncpu[b] > 0) ? sprintf("%.0f%%", 100*cpu[b]/(el[b]*ncpu[b])) : "-"
          me = (req[b] > 0 && rss[b] > 0) ? sprintf("%.0f%%", 100*rss[b]/req[b]) : "-"
          if (i <= 25) printf "%-18s %-14s %10s %5d %6s %8s %8s %6s\n", b, state[b], hms(el[b]), ncpu[b], ce, (req[b] ? human(req[b]) : "-"), (rss[b] ? human(rss[b]) : "-"), me
          if (el[b] > 0) { done++; cores = cpu[b]/el[b]; if (cores > maxcores) maxcores = cores; if (rss[b] > maxrss) maxrss = rss[b]; alloc = ncpu[b]; reqm = req[b] }
          if (state[b] == "OUT_OF_MEMORY") oom++
          if (state[b] == "TIMEOUT") tout++
        }
        if (n > 25) printf "... and %d more\n", n - 25
        if (oom)  printf "tip: %d ran OUT_OF_MEMORY -> raise --mem (highest peak seen: %s)\n", oom, human(maxrss)
        if (tout) printf "tip: %d hit TIMEOUT -> raise --time or split the work\n", tout
        if (done && alloc > 1 && maxcores < 0.5*alloc)
          printf "tip: used at most %.1f of %d CPUs -> --cpus-per-task=%d would do (unless the extra CPUs are there on purpose, e.g. to spread tasks)\n", maxcores, alloc, (maxcores < 1 ? 1 : int(maxcores + 0.9))
        if (done && reqm > 0 && maxrss > 0 && maxrss < 0.5*reqm && !oom) {
          sug = maxrss * 1.3; if (sug < 1024) sug = 1024
          printf "tip: peak memory %s of %s requested -> --mem=%dG leaves 30%% headroom\n", human(maxrss), human(reqm), int(sug/1024 + 0.999)
        }
      }'
  done
}

# Jobs from the last N hours, with a count per state.
recentjobs() {
  local hours=24 failed=0
  while (($#)); do
    case "$1" in
      --help|-h) echo "Usage: recentjobs [HOURS] [--failed]   (default: last 24 hours)"; return 0 ;;
      --failed|-f) failed=1; shift ;;
      *) [[ "$1" =~ ^[0-9]+$ ]] || { hpc_die "unknown option: $1"; return 1; }; hours="$1"; shift ;;
    esac
  done
  hpc_need sacct || return 1
  local rows
  rows="$(sacct -X -n -P -u "$(hpc_user)" -S "now-${hours}hours" -o JobID,JobName,State,ExitCode,Elapsed,Start 2>&1)" || { echo "$rows" >&2; return 1; }
  [[ -n "$rows" ]] || { echo "No jobs in the last ${hours}h."; return 0; }
  awk -F'|' -v failed="$failed" '
    { split($3, s, " "); st = s[1]; count[st]++
      if (failed && st ~ /^(COMPLETED|RUNNING|PENDING)$/) next
      if (!hdr++) printf "%-18s %-28s %-14s %-6s %10s  %s\n", "JOBID", "NAME", "STATE", "EXIT", "ELAPSED", "START"
      printf "%-18s %-28s %-14s %-6s %10s  %s\n", $1, substr($2, 1, 28), st, $4, $5, $6 }
    END { if (failed && !hdr) print "No failed jobs."
          printf "\n"; for (k in count) printf "%s=%d  ", k, count[k]; printf "\n"
          if (count["FAILED"] || count["OUT_OF_MEMORY"] || count["TIMEOUT"] || count["NODE_FAIL"])
            print "joblog -e JOBID shows the error log; jobeff JOBID shows what it used." }' <<<"$rows"
}

stalejobs() {
  local older_than="24:00:00" states="R,PD,CG"
  while (($#)); do
    case "$1" in
      --older-than) hpc_optarg "$@" || return 1; older_than="$2"; shift 2 ;;
      --states) hpc_optarg "$@" || return 1; states="$2"; shift 2 ;;
      --help|-h) echo "Usage: stalejobs [--older-than AGE] [--states R,PD,CG]"; return 0 ;;
      *) hpc_die "unknown option: $1"; return 1 ;;
    esac
  done
  hpc_need squeue || return 1
  local threshold found=0 jobid state elapsed partition name reason
  threshold="$(hpc_age_to_seconds "$older_than")"
  while IFS='|' read -r jobid state elapsed partition name reason; do
    if (( $(hpc_age_to_seconds "$elapsed") >= threshold )); then
      ((found++)) || printf '%-18s %-10s %-12s %-16s %-32s %s\n' JOBID STATE ELAPSED PARTITION NAME REASON
      printf '%-18s %-10s %-12s %-16s %-32s %s\n' "$jobid" "$state" "$elapsed" "$partition" "$name" "$reason"
    fi
  done < <(squeue -h -u "$(hpc_user)" -t "$states" -o '%i|%T|%M|%P|%j|%R')
  (( found )) || echo "No jobs older than $older_than."
  return 0
}

killstale() {
  local older_than="24:00:00" states="R,PD,CG" yes=0 jobs=() threshold jobid state elapsed partition name reason
  while (($#)); do
    case "$1" in
      --older-than) hpc_optarg "$@" || return 1; older_than="$2"; shift 2 ;;
      --states) hpc_optarg "$@" || return 1; states="$2"; shift 2 ;;
      --yes) yes=1; shift ;;
      --help|-h) echo "Usage: killstale [--older-than AGE] [--states R,PD,CG] [--yes]"; return 0 ;;
      *) hpc_die "unknown option: $1"; return 1 ;;
    esac
  done
  hpc_need squeue || return 1; hpc_need scancel || return 1
  threshold="$(hpc_age_to_seconds "$older_than")"
  while IFS='|' read -r jobid state elapsed partition name reason; do
    if (( $(hpc_age_to_seconds "$elapsed") >= threshold )); then
      jobs+=("$jobid")
      printf '%-18s %-10s %-12s %-16s %-32s %s\n' "$jobid" "$state" "$elapsed" "$partition" "$name" "$reason"
    fi
  done < <(squeue -h -u "$(hpc_user)" -t "$states" -o '%i|%T|%M|%P|%j|%R')
  ((${#jobs[@]} == 0)) && { echo "No stale jobs matched."; return 0; }
  if (( yes )); then scancel "${jobs[@]}"; echo "Cancelled ${#jobs[@]} job(s)."; else echo; echo "Dry-run only. Re-run with --yes."; fi
}

# The log directories a job script writes to (from --output/--error/--chdir in
# its #SBATCH header, overridden by extra command-line args). Slurm does not
# create them: if logs/ is missing the job fails without leaving any log.
_hpc_logdirs() {
  local script="$1"; shift
  local chdir="" line opt skip=0 i p dir
  local -a outs=() toks=()

  _hpc_logdirs_scan() {
    for ((i=0; i<${#toks[@]}; i++)); do
      if (( skip )); then skip=0; continue; fi
      case "${toks[i]}" in
        --output=*|--error=*) outs+=("${toks[i]#*=}") ;;
        --output|--error|-o|-e) outs+=("${toks[i+1]:-}"); skip=1 ;;
        -o?*|-e?*) outs+=("${toks[i]:2}") ;;
        --chdir=*) chdir="${toks[i]#*=}" ;;
        --chdir|-D) chdir="${toks[i+1]:-}"; skip=1 ;;
        -D?*) chdir="${toks[i]:2}" ;;
      esac
    done
    skip=0
  }

  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ "$line" =~ ^[[:space:]]*$ ]] && continue
    if [[ "$line" =~ ^#SBATCH[[:space:]]+(.*)$ ]]; then
      opt="${BASH_REMATCH[1]%%[[:space:]]#*}"
      read -r -a toks <<<"$opt"
      _hpc_logdirs_scan
    elif [[ "$line" == \#* ]]; then
      continue
    else
      break   # sbatch stops reading directives at the first command
    fi
  done < "$script"
  toks=("$@"); _hpc_logdirs_scan

  chdir="${chdir%\"}"; chdir="${chdir#\"}"
  for p in "${outs[@]}"; do
    p="${p%\"}"; p="${p#\"}"; p="${p%\'}"; p="${p#\'}"
    [[ -z "$p" || "$p" == *'$'* || "$p" == '~'* ]] && continue   # sbatch does not expand these either
    dir="$(dirname -- "$p")"
    [[ "$dir" == *%* ]] && continue
    if [[ "$dir" != /* && -n "$chdir" ]]; then dir="${chdir%/}/$dir"; fi
    [[ "$dir" == "." ]] && continue
    printf '%s\n' "$dir"
  done | awk '!seen[$0]++'
}

submitjob() {
  local dry=0 script out jobid dir
  local -a args=()
  while (($#)); do
    case "$1" in
      --dry-run) dry=1; shift ;;
      --help|-h)
        echo "Usage: submitjob [--dry-run] [SBATCH_ARGS...] SCRIPT"
        echo "  sbatch, but it first creates the log directories named by --output/--error"
        echo "  (Slurm will not, and the job then fails without any log) and prints next steps."
        return 0 ;;
      *) args+=("$1"); shift ;;
    esac
  done
  ((${#args[@]}>0)) || { hpc_die "missing script"; return 1; }
  script="${args[-1]}"
  [[ -f "$script" ]] || { hpc_die "script not found: $script"; return 1; }

  while IFS= read -r dir; do
    [[ -z "$dir" || -d "$dir" ]] && continue
    if ((dry)); then echo "mkdir -p $dir"; else mkdir -p -- "$dir" && echo "created log dir: $dir"; fi
  done < <(_hpc_logdirs "$script" "${args[@]:0:${#args[@]}-1}")

  if ((dry)); then echo "sbatch ${args[*]}"; return 0; fi
  hpc_need sbatch || return 1
  out="$(sbatch --parsable "${args[@]}")" || return 1
  jobid="${out%%;*}"
  echo "Submitted job $jobid"
  printf '  %-22s %s\n' "myqueue" "is it running?" "whyjob $jobid" "why is it still pending?" "joblog $jobid -f" "follow its output"
}

# ---------------------------------------------------------------- processes

procs() {
  local all_users=0 pattern="" long=0
  while (($#)); do
    case "$1" in
      --help|-h) echo "Usage: procs [--all-users] [--pattern REGEX] [--long]"; return 0 ;;
      --all-users|-a) all_users=1; shift ;;
      --pattern|-p) hpc_optarg "$@" || return 1; pattern="$2"; shift 2 ;;
      --long|-l) long=1; shift ;;
      *) hpc_die "unknown option: $1"; return 1 ;;
    esac
  done
  local -a cmd
  if (( all_users )); then cmd=(ps -eo user,pid,ppid,stat,etime,%cpu,%mem,cmd); else cmd=(ps -u "$(hpc_uid)" -o user,pid,ppid,stat,etime,%cpu,%mem,cmd); fi
  # Hide the ps/awk helpers of this very call (children of this shell).
  "${cmd[@]}" | awk -v pat="$pattern" -v self="$$" '
    NR == 1 { print; next }
    $3 == self && ($8 == "ps" || $8 == "awk") { next }
    pat != "" && $0 !~ pat { next }
    { print }' | { if (( long )); then cat; else awk 'NR==1 || $4 !~ /Z/ {print}'; fi; }
}

procdoctor() {
  local pattern="" older_than="12:00:00"
  while (($#)); do
    case "$1" in
      --help|-h) echo "Usage: procdoctor [--pattern REGEX] [--older-than AGE]"; return 0 ;;
      --pattern|-p) hpc_optarg "$@" || return 1; pattern="$2"; shift 2 ;;
      --older-than) hpc_optarg "$@" || return 1; older_than="$2"; shift 2 ;;
      *) hpc_die "unknown option: $1"; return 1 ;;
    esac
  done
  local threshold; threshold="$(hpc_age_to_seconds "$older_than")"
  ps -u "$(hpc_uid)" -o user=,pid=,ppid=,stat=,etime=,%cpu=,%mem=,cmd= | awk -v pat="$pattern" -v threshold="$threshold" '
    function age_seconds(age,a,b,d,t,n){d=0;if(age~/-/){split(age,a,"-");d=a[1]+0;t=a[2]}else{t=age};n=split(t,b,":");if(n==1)return d*86400+b[1];if(n==2)return d*86400+b[1]*60+b[2];return d*86400+b[1]*3600+b[2]*60+b[3]}
    function classify(ppid,stat,age,cpu,cmd,sec){sec=age_seconds(age);if(stat~/Z/)return "ZOMBIE";if(cmd~/procdoctor|procs|awk |ps -u/)return "SELF";if(cmd~/vscode-server|pylance|python-env-tools|server.bundle.js/)return "OK_EDITOR";if(cmd~/squeue|while|until|sleep|grep|tail -f|nohup/&&ppid==1&&sec>=threshold)return "STALE_WATCHER";if(cmd~/python|Rscript|julia|matlab/&&cpu+0>1)return "ACTIVE_COMPUTE";if(cmd~/python|Rscript|julia|matlab|bash -c/&&sec>=threshold&&cpu+0<0.1)return "REVIEW_IDLE_OLD";return "OK_OR_SHORT"}
    BEGIN{printf "%-16s %-9s %-8s %-6s %-12s %-6s %-6s %s\n","CLASS","PID","PPID","STAT","ELAPSED","%CPU","%MEM","CMD"}
    {user=$1;pid=$2;ppid=$3;stat=$4;etime=$5;cpu=$6;mem=$7;cmd=$0;sub(/^[[:space:]]*([^[:space:]]+[[:space:]]+){7}/,"",cmd);if(pat!=""&&cmd!~pat)next;c=classify(ppid,stat,etime,cpu,cmd);if(c=="SELF")next;printf "%-16s %-9s %-8s %-6s %-12s %-6s %-6s %s\n",c,pid,ppid,stat,etime,cpu,mem,cmd}'
}

killproc() {
  local pattern="" yes=0 sig="TERM" uid owner got_pid ppid stat etime cpu mem cmd pid_uid p
  local -a pids=() matches=()
  while (($#)); do
    case "$1" in
      --help|-h) echo "Usage: killproc PID [PID...] [--yes] | killproc --pattern REGEX [--yes]   [--signal TERM|KILL|INT|HUP]"; return 0 ;;
      --pid) hpc_optarg "$@" || return 1; pids+=("$2"); shift 2 ;;
      --pattern|-p) hpc_optarg "$@" || return 1; pattern="$2"; shift 2 ;;
      --yes|-y) yes=1; shift ;;
      --signal|-s) hpc_optarg "$@" || return 1; sig="${2#SIG}"; shift 2 ;;
      [0-9]*) pids+=("$1"); shift ;;
      *) hpc_die "unknown option: $1"; return 1 ;;
    esac
  done
  ((${#pids[@]})) || [[ -n "$pattern" ]] || { hpc_die "give a PID or --pattern REGEX"; return 1; }
  [[ "$sig" =~ ^(TERM|KILL|INT|HUP)$ ]] || { hpc_die "unsupported signal: $sig"; return 1; }
  uid="$(hpc_uid)"
  for p in "${pids[@]}"; do
    [[ "$p" =~ ^[0-9]+$ ]] || { hpc_die "not a PID: $p"; return 1; }
    pid_uid="$(ps -o uid= -p "$p" 2>/dev/null | awk '{print $1}')"
    [[ -n "$pid_uid" ]] || { hpc_die "PID not found: $p"; return 1; }
    [[ "$pid_uid" == "$uid" ]] || { hpc_die "PID $p is not owned by $(hpc_user)"; return 1; }
    matches+=("$p")
  done
  if ((${#pids[@]})); then ps -p "$(IFS=,; echo "${pids[*]}")" -o user,pid,ppid,stat,etime,%cpu,%mem,cmd; fi
  if [[ -n "$pattern" ]]; then
    while read -r owner got_pid ppid stat etime cpu mem cmd; do
      [[ "$got_pid" == "$$" || "$got_pid" == "$PPID" ]] && continue
      [[ "$cmd" == *killproc* || "$cmd" == awk* || "$cmd" == "ps "* ]] && continue
      matches+=("$got_pid")
      printf '%-12s %-8s %-8s %-6s %-12s %-6s %-6s %s\n' "$owner" "$got_pid" "$ppid" "$stat" "$etime" "$cpu" "$mem" "$cmd"
    done < <(ps -u "$uid" -o user=,pid=,ppid=,stat=,etime=,%cpu=,%mem=,cmd= | awk -v pat="$pattern" '$0 ~ pat {print}')
  fi
  ((${#matches[@]} == 0)) && { echo "No matching processes."; return 0; }
  if (( yes )); then kill "-$sig" "${matches[@]}" && echo "Sent SIG$sig to ${#matches[@]} process(es)."; else echo; echo "Dry-run only. Re-run with --yes to kill ${#matches[@]} process(es)."; fi
}

# ---------------------------------------------------------------- misc

accounts() { hpc_need sacctmgr || return 1; echo "== Accounts =="; sacctmgr -n list account format=Account,Description,Organization; echo "== Users =="; sacctmgr -n list user format=User,Account; }
storage() { local long=0 root; [[ "${1:-}" == "--long" || "${1:-}" == "-l" ]] && long=1; for root in /home /project /shared; do echo "== $root =="; if [[ -d "$root" ]]; then if ((long)); then ls -lah "$root"; else ls -1 "$root"; fi; else echo "not present"; fi; echo; done; }
zombies() { ps -u "$(hpc_uid)" -o user,pid,ppid,stat,etime,cmd | awk 'NR==1 || $4~/Z/'; }
snapshot() { echo "== Host =="; hostname; date; echo; echo "== Nodes =="; nodefree 2>/dev/null || echo "SLURM node query unavailable"; echo; echo "== Queue =="; myqueue 2>/dev/null || echo "SLURM queue unavailable"; echo; echo "== Process Doctor =="; procdoctor | head -40; }
tg() { python3 - "$@" <<'PY'
import os, sys, urllib.parse, urllib.request
token=os.getenv('TELEGRAM_BOT_TOKEN'); chat=os.getenv('TELEGRAM_CHAT_ID'); msg=' '.join(sys.argv[1:]).strip()
if not token or not chat: print('error: set TELEGRAM_BOT_TOKEN and TELEGRAM_CHAT_ID', file=sys.stderr); raise SystemExit(2)
if not msg: print('usage: tg MESSAGE...', file=sys.stderr); raise SystemExit(2)
url=f'https://api.telegram.org/bot{token}/sendMessage'; data=urllib.parse.urlencode({'chat_id':chat,'text':msg}).encode(); urllib.request.urlopen(urllib.request.Request(url,data=data,method='POST'),timeout=20).read()
PY
}

clusterpulse() { echo "=== FREE NODES ==="; nodefree; echo; echo "=== BEST NODE ==="; bestnode; echo; echo "=== QUEUE ==="; myqueue; echo; echo "=== PROCESS DOCTOR ==="; procdoctor | head -40; }
hpchelp() { cat <<'USAGE'
Nodes:
  nodestats             all nodes with CPU(A/I/O/T), FREECPU, mem, GRES
  nodefree              only nodes with idle CPUs
  bestnode              best node by idle CPUs
  nodeinfo 1            scontrol show node node01   (nodeinfo 123 -> node01 node02 node03)
  nodehealth 7          load / memory / users on node07 over ssh

Jobs (JOBID defaults to your most recent job):
  submitjob job.sh      sbatch, but creates the log dir first and prints next steps
  myqueue [-w]          your jobs + pending reasons (-w refreshes every 30s)
  whyjob [JOBID]        why is it pending? in plain words, with the fix
  joblog [JOBID] [-f]   find and show a job's log (-e stderr, 12345_3 one array task)
  jobeff [JOBID]        CPU / memory used vs requested, with a sizing tip
  recentjobs [HOURS]    what ran lately (--failed: only the failures)
  stalejobs             old running/pending jobs, report only
  killstale             cancel stale jobs, dry-run unless --yes

Processes (login node):
  procs                 your processes
  procdoctor            classify processes: stale watchers, idle old, zombies
  killproc PID          dry-run kill; add --yes to act
  zombies               zombie processes

Other:
  accounts              SLURM accounts/users
  storage               list /home /project /shared
  snapshot              compact node/job/process status
  clusterpulse          free nodes + best node + queue + processes
  tg "message"          Telegram message
USAGE
}

# Tab-complete your job IDs for the job helpers (interactive shells only).
if [[ $- == *i* ]]; then
  _hpc_complete_jobids() {
    local cur="${COMP_WORDS[COMP_CWORD]}"
    [[ "$cur" == -* ]] && return 0
    mapfile -t COMPREPLY < <(compgen -W "$(squeue -h -u "$(hpc_user)" -o '%i' 2>/dev/null)" -- "$cur")
  }
  complete -F _hpc_complete_jobids whyjob joblog jobeff 2>/dev/null
fi
