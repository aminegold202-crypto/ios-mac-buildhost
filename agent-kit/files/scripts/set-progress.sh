#!/bin/sh
# Multi-task + overall progress updater for OpenCode tasks.
#
# TASK FILES (one per task, never overwrite an unfinished task):
#   task.txt, task2.txt, task3.txt, ...     "<pct>% - <note>"
#   - A genuinely NEW task gets the lowest-numbered free/100%-complete slot
#     (task.txt if unused or 100%, else task2.txt, task3.txt, ...).
#   - An unfinished task file is NEVER overwritten by another task.
#   - A 100% task file may be reused for a new task.
#   - The currently active task file is tracked in $AV/active-task.
#   - step/note/part/done/explicit-set always operate on the active task file.
#   - `use <n|name>` switches the active task (resume a paused task);
#     `list` shows all task files with the active one marked `*`.
#
# fuction.txt = PERCENT OF THE CURRENT +STEP INCREMENT (NOT the task %!):
#   It answers "how far along is the current +5% step (e.g. 70% -> 75%)?"
#   Updated in +5% increments at real sub-progress milestones (part +5):
#   - task just reached 70% (new step starts):      fuction = 0%
#   - one real milestone done:                      part +5  -> 5%
#   - half way through the work for 75%:            part +5 x10 -> 50%
#   - 90% of the way to the next +5%:               part +5 x18 -> 90%
#   - step completes -> task becomes 75%:           fuction resets to 0%
#   - task 100% (done):                             fuction = 100%
#   `part <0-100>` sets the progress within the current step; start/step reset
#   it to 0%; done sets 100%. Per-task value is kept in $AV/within-<taskname>
#   and restored by `use`. Written automatically; NEVER hand-edit fuction.txt.
#
# overall.txt  "overall pct% - <note>"   ONLY for port / reconstruction projects
#   (Madeira, MDRG, Goddess, DG64, ...). Milestone-based: moved ONLY by an
#   explicit `overall <pct> "<reason>"` call. Non-port tasks never touch it.
#   There is NO overall2.txt.
#
# Usage:
#   set-progress.sh start --new-task "<note>"   Allocate a new task file at 0%
#                                               (0 units done; fuction 0%; never
#                                               overwrites an unfinished task file).
#   set-progress.sh start "<task note>"         Same as above.
#                                               (continuation replies like "complete"/"continue"/
#                                               "finish"/"resume" are the SAME task: use step/note/
#                                               part/use, NEVER start)
#   set-progress.sh part  <0-95|+N> ["<note>"]  Advance fuction.txt = % progress of the current
#                                               +STEP increment in +5% increments (task % unchanged):
#                                               `part +5` adds 5%, `part 50` sets 50% (multiple of 5,
#                                               capped at 95 until `step`/`done`); optional note refresh
#   set-progress.sh step  "<note>"              Advance active task by STEP_PCT; fuction resets to 0%
#                                               (or 100% if task reaches 100%)
#   set-progress.sh note  "<note>"              Keep active task % and step progress; refresh note
#   set-progress.sh done  "<note>"              Mark active task 100% (requires >= 100-STEP_PCT);
#                                               fuction = 100%
#   set-progress.sh use   <n|taskN.txt>         Switch active task to task n (1=task.txt, 2=task2.txt, ...)
#   set-progress.sh list                        List all task files (active marked *)
#   set-progress.sh overall <pct> "<note>"      Set overall.txt (port/reconstruction %) explicitly
#   set-progress.sh status                      Print active task + overall.txt + fuction.txt
#   set-progress.sh <pct> "<note>"              Explicit active-task set: pct = completed units × STEP_PCT
#                                               (0-100, multiple of STEP_PCT); fuction resets 0%
#                                               unless pct=100
#
# overall.txt is milestone-based: an honest estimate of the port/reconstruction's
# real completion against the original's full scope (faithful-reconstruction
# evidence ledger). start/step/note/part/done/use NEVER move it. 100% only when
# the Definition of Done is met (every feature evidence-backed, tested, no
# placeholders/simplified approximations).
#
# STEP_PCT is read from PROGRESS_STEP (default 5; PROGRESS_STEP=1 or 2 for fine tasks).
# Real percent = planned deliverable units, NOT tool calls: one `step` per completed
# planned unit with passed acceptance evidence; reading/inspection/planning/helper
# edits/memory edits are never units. `done` refuses to jump more than one step to
# 100%, so unrecorded units cannot be hidden.
# Files written:
#   /var/jb/var/mobile/task.txt, task2.txt, task3.txt, ...  active task file
#   /var/jb/var/mobile/fuction.txt     "<pct>%" = % progress of the current +STEP increment (0-100)
#   /var/jb/var/mobile/overall.txt     "overall <pct>% - <note>" (ports/reconstructions only)
#   /var/jb/tmp/av43/progress-pct, progress-note, overall-pct, active-task, within-<taskname>
set -eu

BASE="${PROGRESS_BASE:-/var/jb/var/mobile}"
AV="${PROGRESS_AV:-/var/jb/tmp/av43}"
FUCTION="$BASE/fuction.txt"
OVERALL="$BASE/overall.txt"
SID="$(printf '%s' "${OPENCODE_SESSION_ID:-}" | tr -cd 'A-Za-z0-9_-')"
ACTIVE_GLOBAL="$AV/active-task"
if [ -n "$SID" ]; then
	ACTIVE_FILE="$AV/active-task-$SID"
else
	ACTIVE_FILE="$ACTIVE_GLOBAL"
fi
LOCK="$AV/.lock"
LOCKED=0
PCT_FILE="$AV/progress-pct"
NOTE_FILE="$AV/progress-note"
OVERALL_PCT_FILE="$AV/overall-pct"

usage() {
	cat <<'USAGE' >&2
usage:
  set-progress.sh start --new-task "<note>"  allocate next free task file (task.txt, task2.txt, ...) at 0% (0 units), fuction 0%
  set-progress.sh start "<task note>"        same as above (never overwrites an unfinished task file)
  (continuation replies like "complete"/"continue"/"finish"/"resume" are the SAME task: use step/note/part/use, NEVER start)
  set-progress.sh part  <0-95|+N> ["<note>"] fuction.txt = % progress of the current +STEP increment, +5% increments (e.g. part +5, or part 50; task % unchanged)
  set-progress.sh step  "<note>"             advance active task by STEP_PCT; fuction resets to 0%
  set-progress.sh note  "<note>"             refresh active task note without changing % or step progress
  set-progress.sh done  "<note>"             mark active task 100% (needs >= 100-STEP_PCT); fuction = 100%
  set-progress.sh use   <n|taskN.txt>        switch active task (1=task.txt, 2=task2.txt, ...)
  set-progress.sh list                       list all task files (* = active)
  set-progress.sh overall <pct> "<note>"     set overall.txt (ports / reconstructions) explicitly
  set-progress.sh status                     print active task + overall.txt + fuction.txt
  set-progress.sh <pct> "<note>"             explicit active-task set = completed units × STEP_PCT (multiple of STEP_PCT, 0-100)
USAGE
	exit 2
}

fail() {
	printf 'set-progress.sh: %s\n' "$*" >&2
	exit 1
}

release_lock() {
	if [ "${LOCKED:-0}" -eq 1 ]; then
		rmdir "$LOCK" 2>/dev/null || true
		LOCKED=0
	fi
}

acquire_lock() {
	mkdir -p "$AV" 2>/dev/null || true
	i=0
	while ! mkdir "$LOCK" 2>/dev/null; do
		i=$((i + 1))
		if [ "$i" -ge 200 ]; then
			fail "progress lock busy: $LOCK (remove it if stale)"
		fi
		sleep 0.05 2>/dev/null || sleep 1
	done
	LOCKED=1
	trap 'release_lock' EXIT INT TERM HUP
}

normalize_pct() {
	p="$1"
	case "$p" in
		''|*[!0-9]*) return 1 ;;
	esac
	p="$(printf '%s' "$p" | sed 's/^0*//')"
	if [ -z "$p" ]; then
		p=0
	fi
	if [ "$p" -gt 100 ]; then
		return 1
	fi
	printf '%s\n' "$p"
}

step_size() {
	s="${PROGRESS_STEP:-5}"
	case "$s" in
		''|*[!0-9]*) fail "invalid PROGRESS_STEP: $s (expected 1-100)" ;;
	esac
	s="$(normalize_pct "$s")" || fail "invalid PROGRESS_STEP: $s (expected 1-100)"
	[ "$s" -ge 1 ] || fail "invalid PROGRESS_STEP: expected 1-100"
	printf '%s\n' "$s"
}

task_name() {
	n="$1"
	if [ "$n" -eq 1 ]; then
		printf 'task.txt\n'
	else
		printf 'task%s.txt\n' "$n"
	fi
}

task_path() {
	printf '%s/%s\n' "$BASE" "$(task_name "$1")"
}

pct_of_file() {
	sed -n '1s/^\([0-9][0-9]*\)%.*/\1/p' "$1" 2>/dev/null
}

# active_name: filename of the active task (task.txt, task2.txt, ...) or empty
active_name() {
	for pf in "$ACTIVE_FILE" "$ACTIVE_GLOBAL"; do
		if [ -f "$pf" ]; then
			n="$(head -n 1 "$pf" | tr -cd 'A-Za-z0-9._-')"
			case "$n" in
				task.txt|task[0-9]*.txt)
					printf '%s\n' "$n"
					return 0
					;;
			esac
		fi
	done
	if [ -f "$BASE/task.txt" ]; then
		printf 'task.txt\n'
		return 0
	fi
	return 1
}

active_path() {
	n="$(active_name)" || return 1
	printf '%s/%s\n' "$BASE" "$n"
}

set_active() {
	mkdir -p "$AV"
	# session-specific pointer (so parallel sessions cannot hijack each other)
	# plus a global mirror of the most recently active task for inspection.
	printf '%s\n' "$1" > "$ACTIVE_FILE"
	if [ "$ACTIVE_FILE" != "$ACTIVE_GLOBAL" ]; then
		printf '%s\n' "$1" > "$ACTIVE_GLOBAL"
	fi
}

# next_slot: lowest n whose task file is missing OR already 100% (reusable).
next_slot() {
	n=1
	while [ "$n" -lt 1000 ]; do
		f="$(task_path "$n")"
		if [ ! -f "$f" ]; then
			printf '%s\n' "$n"
			return 0
		fi
		p="$(pct_of_file "$f")"
		if [ -n "$p" ] && [ "$p" -ge 100 ]; then
			printf '%s\n' "$n"
			return 0
		fi
		n=$((n + 1))
	done
	fail "no free task slot (task.txt..task999.txt all unfinished)"
}

# current_pct: active task file percent, fallback av cache.
current_pct() {
	f="$(active_path 2>/dev/null || true)"
	if [ -n "${f:-}" ] && [ -f "$f" ]; then
		p="$(pct_of_file "$f")"
		if [ -n "$p" ]; then
			normalize_pct "$p" && return 0
		fi
	fi
	if [ -f "$PCT_FILE" ]; then
		p="$(tr -cd '0-9' < "$PCT_FILE")"
		if [ -n "$p" ]; then
			normalize_pct "$p" && return 0
		fi
	fi
	return 1
}

# overall_pct: current overall.txt percent (or cache), 0 if not set yet.
overall_pct() {
	if [ -f "$OVERALL_PCT_FILE" ]; then
		p="$(tr -cd '0-9' < "$OVERALL_PCT_FILE")"
		if [ -n "$p" ]; then
			normalize_pct "$p" && return 0
		fi
	fi
	if [ -f "$OVERALL" ]; then
		p="$(sed -n '1s/^overall \([0-9][0-9]*\)%.*/\1/p' "$OVERALL")"
		if [ -n "$p" ]; then
			normalize_pct "$p" && return 0
		fi
	fi
	return 1
}

# within_file <taskname>: per-task storage for fuction.txt (current-step progress).
within_file() {
	printf '%s/within-%s\n' "$AV" "$1"
}

# current_within: fuction % of the active task (0-100).
# 100% task -> 100; otherwise stored within-<taskname> (default 0).
current_within() {
	name="$(active_name 2>/dev/null || true)"
	if [ -z "${name:-}" ]; then
		printf '0\n'
		return 0
	fi
	p="$(pct_of_file "$BASE/$name" 2>/dev/null || true)"
	if [ -n "${p:-}" ] && [ "$p" -ge 100 ]; then
		printf '100\n'
		return 0
	fi
	wf="$(within_file "$name")"
	if [ -f "$wf" ]; then
		w="$(tr -cd '0-9' < "$wf")"
		if [ -n "$w" ] && [ "$w" -le 100 ]; then
			printf '%s\n' "$w"
			return 0
		fi
	fi
	printf '0\n'
}

# write_within <within 0-100>: store for active task + write fuction.txt.
write_within() {
	w="$1"
	name="$(active_name 2>/dev/null || true)"
	[ -n "${name:-}" ] || name="task.txt"
	mkdir -p "$AV" "$BASE"
	printf '%s\n' "$w" > "$(within_file "$name")"
	printf '%s%%\n' "$w" > "$FUCTION"
}

# write_overall <pct> <note>: the ONLY writer of overall.txt.
write_overall() {
	pct="$1"; note="$2"
	ts="$(date -u '+%Y-%m-%d %H:%M:%S')"
	mkdir -p "$BASE" "$AV"
	printf '%s\n' "$pct" > "$OVERALL_PCT_FILE"
	printf '%s\n' "overall $pct% - $note" > "$OVERALL"
	printf '%s\n' "$ts | overall $pct% | $note"
}

# write_task <pct> <note> <within>: writes ACTIVE task file + its fuction % + av cache.
# Never touches overall.txt and never touches other task files.
write_task() {
	pct="$1"
	note="$2"
	within="$3"
	ts="$(date -u '+%Y-%m-%d %H:%M:%S')"
	name="$(active_name 2>/dev/null || true)"
	[ -n "${name:-}" ] || name="task.txt"
	f="$BASE/$name"
	mkdir -p "$BASE" "$AV"
	set_active "$name"
	printf '%s\n' "$pct" > "$PCT_FILE"
	printf '%s\n' "$note" > "$NOTE_FILE"
	printf '%s\n' "$pct% - $note" > "$f"
	printf '%s\n' "$within" > "$(within_file "$name")"
	printf '%s%%\n' "$within" > "$FUCTION"
	printf '%s\n' "$ts | $name | $pct% | $note"
	printf 'fuction.txt: %s%% (current +%s%% step progress)\n' "$within" "$(step_size)"
}

[ $# -gt 0 ] || usage

cmd="$1"
case "$cmd" in
	start)
		acquire_lock
		shift
		# tolerate/ignore old flags so stale callers don't break
		while [ $# -gt 0 ]; do
			case "$1" in
				--new-task|--force) shift ;;
				--port|--other) shift ;;
				--) shift; break ;;
				*) break ;;
			esac
		done
		[ $# -ge 1 ] && [ -n "$1" ] || usage
		slot="$(next_slot)"
		set_active "$(task_name "$slot")"
		write_task 0 "$1" 0
		;;
	part)
		[ $# -ge 2 ] && [ -n "$2" ] || usage
		acquire_lock
		cur="$(current_pct)" || fail "no current task; use 'start --new-task \"<task>\"' first"
		[ "$cur" -lt 100 ] || fail "active task $(active_name) is at 100%; fuction.txt is 100% (resume another task with 'use <n>' or start a new task)"
		arg="$2"
		case "$arg" in
			+[0-9]*)
				inc="$(normalize_pct "${arg#+}")" || fail "invalid part increment: $2 (expected +5, +10, ...)"
				[ "$inc" -gt 0 ] || fail "invalid part increment: $2 (expected +5, +10, ...)"
				[ $((inc % 5)) -eq 0 ] || fail "fuction.txt updates in +5% increments (got +$inc)"
				curw="$(current_within)"
				w=$((curw + inc))
				[ "$w" -le 95 ] || w=95
				;;
			*)
				w="$(normalize_pct "$arg")" || fail "invalid part percent: $arg (expected 0-95, or +5 to increment)"
				[ $((w % 5)) -eq 0 ] || fail "fuction.txt updates in +5% increments (got $w%; use a multiple of 5, e.g. part +5 or part 50)"
				[ "$w" -le 95 ] || fail "part 100 is reserved for done; while the unit is in progress use at most part 95 (or part +5)"
				;;
		esac
		if [ $# -ge 3 ] && [ -n "$3" ]; then
			write_task "$cur" "$3" "$w"
		else
			write_within "$w"
			ts="$(date -u '+%Y-%m-%d %H:%M:%S')"
			printf '%s\n' "$ts | $(active_name) | $cur% | step progress ${w}% (fuction.txt)"
		fi
		;;
	step)
		[ $# -ge 2 ] && [ -n "$2" ] || usage
		acquire_lock
		f="$(active_path)" || fail "no current task; use 'start --new-task \"<task>\"' first"
		cur="$(current_pct)" || fail "no current progress in $f"
		[ "$cur" -lt 100 ] || fail "active task $(active_name) is already at 100%; resume another task with 'use <n>' or start a new task with 'start --new-task'"
		inc="$(step_size)"
		next="$((cur + inc))"
		if [ "$next" -gt 100 ]; then next=100; fi
		if [ "$next" -ge 100 ]; then within=100; else within=0; fi
		write_task "$next" "$2" "$within"
		;;
	note)
		[ $# -ge 2 ] && [ -n "$2" ] || usage
		acquire_lock
		cur="$(current_pct)" || fail "no current task; use 'start --new-task \"<task>\"' first"
		within="$(current_within)"
		if [ "$within" -eq 0 ] && [ "$cur" -lt 100 ]; then
			printf 'set-progress.sh: WARNING: fuction.txt is 0%% while active task is %s%%; if you did work on the current unit this turn, call part +5 "<real milestone>" BEFORE replying (zero-freeze rule).\n' "$cur" >&2
		fi
		write_task "$cur" "$2" "$within"
		;;
	done|complete)
		[ $# -ge 2 ] && [ -n "$2" ] || usage
		acquire_lock
		cur="$(current_pct)" || fail "no current task; use 'start --new-task \"<task>\"' first"
		inc="$(step_size)"
		min_done=$((100 - inc))
		if [ "$cur" -lt "$min_done" ]; then
			fail "refusing fake jump from ${cur}% to 100% (step ${inc}%): call 'step' once per completed work unit until >= ${min_done}% first; for a genuinely small task use PROGRESS_STEP=N (e.g. PROGRESS_STEP=25 done ...)"
		fi
		write_task 100 "$2" 100
		;;
	use)
		[ $# -ge 2 ] && [ -n "$2" ] || usage
		acquire_lock
		arg="$2"
		case "$arg" in
			*task*.txt)
				name="$(basename "$arg")"
				[ -f "$BASE/$name" ] || fail "no such task file: $name"
				;;
			*[!0-9]*)
				fail "use expects a task number (1=task.txt, 2=task2.txt, ...) or taskN.txt filename"
				;;
			*)
				name="$(task_name "$arg")"
				[ -f "$BASE/$name" ] || fail "no such task file: $name"
				;;
		esac
		set_active "$name"
		p="$(pct_of_file "$BASE/$name")"
		if [ -n "$p" ]; then
			printf '%s\n' "$p" > "$PCT_FILE"
			sed -n '1s/^[0-9][0-9]*% - //p' "$BASE/$name" > "$NOTE_FILE"
			w="$(current_within)"
			printf '%s%%\n' "$w" > "$FUCTION"
			printf '%s\n' "$w" > "$(within_file "$name")"
		fi
		printf 'active: %s -> %s\n' "$name" "$(cat "$BASE/$name")"
		[ -f "$FUCTION" ] && printf 'fuction.txt: %s\n' "$(cat "$FUCTION")"
		;;
	list)
		last="$(active_name 2>/dev/null || true)"
		n=1
		found=0
		while [ "$n" -lt 1000 ]; do
			f="$(task_path "$n")"
			if [ ! -f "$f" ]; then
				n=$((n + 1))
				[ "$n" -le 20 ] && continue
				break
			fi
			found=1
			name="$(task_name "$n")"
			if [ "$name" = "$last" ]; then mark='*'; else mark=' '; fi
			printf '%s %s: %s\n' "$mark" "$name" "$(cat "$f")"
			n=$((n + 1))
		done
		[ "$found" -eq 1 ] || fail "no task files yet"
		;;
	overall)
		[ $# -ge 3 ] && [ -n "$3" ] || usage
		acquire_lock
		opct="$(normalize_pct "$2")" || fail "invalid overall percent: $2 (expected 0-100)"
		write_overall "$opct" "$3"
		if [ "$opct" -eq 100 ]; then
			printf 'note: overall 100%% means the port/reconstruction is complete (faithful-reconstruction DoD: every feature evidence-backed, tested, no placeholders/simplified approximations).\n' >&2
		fi
		;;
	status)
		f="$(active_path 2>/dev/null || true)"
		if [ -n "${f:-}" ] && [ -f "$f" ]; then
			cat "$f"
		else
			fail "no task files yet"
		fi
		if [ -f "$OVERALL" ]; then
			cat "$OVERALL"
		fi
		w="$(current_within)"
		filew=""
		if [ -f "$FUCTION" ]; then
			filew="$(tr -cd '0-9' < "$FUCTION")"
		fi
		printf 'fuction.txt: %s%% (active task %s current +%s%% step progress; stored=%s%%)\n' "${filew:-0}" "$(active_name)" "$(step_size)" "$w"
		if [ -n "$filew" ] && [ "$filew" != "$w" ]; then
			printf 'set-progress.sh: WARNING: shared fuction.txt shows %s%% from another session/task but active %s stored progress is %s%%; restore with: set-progress.sh use <n> (or part %s) before replying.\n' "$filew" "$(active_name)" "$w" "$w" >&2
		fi
		;;
	*)
		[ $# -ge 2 ] && [ -n "$2" ] || usage
		acquire_lock
		pct="$(normalize_pct "$cmd")" || fail "invalid percent or command: $cmd (expected 0-100 or start/part/step/note/done/use/list/overall/status)"
		inc="$(step_size)"
		if [ "$pct" -ne 100 ] && [ $((pct % inc)) -ne 0 ]; then
			fail "task.txt % is completed units x ${inc}% (must be a multiple of ${inc}): got ${pct}% (e.g. 5 units = 25%); use 'part' for progress inside the current +${inc}% jump"
		fi
		if [ "$pct" -ge 100 ]; then within=100; else within=0; fi
		write_task "$pct" "$2" "$within"
		;;
esac
