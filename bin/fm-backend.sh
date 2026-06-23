#!/usr/bin/env bash
# Runtime backend helpers for firstmate.
# Default backend is tmux. Set FM_BACKEND=orca, or put FM_BACKEND=orca in
# config/backend.env, to use Orca-managed worktrees and terminals.

fm_backend_init() {
  if [ -z "${FM_ROOT:-}" ]; then
    FM_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
  fi
  FM_STATE="${FM_STATE:-$FM_ROOT/state}"
  if [ -f "$FM_ROOT/config/backend.env" ]; then
    # shellcheck source=/dev/null
    . "$FM_ROOT/config/backend.env"
  fi
}

fm_backend_name() {
  fm_backend_init
  case "${FM_BACKEND:-tmux}" in
    tmux|orca) printf '%s\n' "${FM_BACKEND:-tmux}" ;;
    *) echo "error: unknown FM_BACKEND=${FM_BACKEND}" >&2; return 1 ;;
  esac
}

fm_backend_meta_value() {
  fm_backend_init
  local id=$1 key=$2 meta="$FM_STATE/$id.meta"
  [ -f "$meta" ] || return 1
  grep "^$key=" "$meta" | head -1 | cut -d= -f2-
}

fm_backend_task_id_from_selector() {
  fm_backend_init
  local selector=$1 meta
  case "$selector" in
    fm-*) printf '%s\n' "${selector#fm-}"; return 0 ;;
  esac
  for meta in "$FM_STATE"/*.meta; do
    [ -e "$meta" ] || continue
    if grep -qx "window=$selector" "$meta" 2>/dev/null || grep -qx "terminal=$selector" "$meta" 2>/dev/null; then
      basename "$meta" .meta
      return 0
    fi
  done
  return 1
}

fm_backend_for_selector() {
  fm_backend_init
  local selector=$1 id backend
  case "$selector" in
    *:*) printf '%s\n' tmux; return 0 ;;
  esac
  id=$(fm_backend_task_id_from_selector "$selector" 2>/dev/null || true)
  if [ -n "$id" ]; then
    backend=$(fm_backend_meta_value "$id" backend 2>/dev/null || true)
    [ -n "$backend" ] && { printf '%s\n' "$backend"; return 0; }
  fi
  fm_backend_name
}

fm_backend_tmux_resolve() {
  local selector=$1
  case "$selector" in
    *:*) echo "$selector" ;;
    *) tmux list-windows -a -F '#{session_name}:#{window_name}' | grep -m1 ":$selector\$" \
       || { echo "error: no window named $selector" >&2; return 1; } ;;
  esac
}

fm_backend_orca_terminal() {
  fm_backend_init
  local selector=$1 id terminal
  case "$selector" in
    term_*) echo "$selector"; return 0 ;;
  esac
  id=$(fm_backend_task_id_from_selector "$selector" 2>/dev/null || true)
  [ -n "$id" ] || { echo "error: cannot resolve task for $selector" >&2; return 1; }
  terminal=$(fm_backend_meta_value "$id" terminal 2>/dev/null || true)
  [ -n "$terminal" ] || { echo "error: no Orca terminal recorded for $selector" >&2; return 1; }
  echo "$terminal"
}

fm_backend_capture() {
  local selector=$1 lines=${2:-40} backend terminal
  backend=$(fm_backend_for_selector "$selector")
  case "$backend" in
    tmux)
      tmux capture-pane -p -t "$(fm_backend_tmux_resolve "$selector")" -S -"$lines"
      ;;
    orca)
      terminal=$(fm_backend_orca_terminal "$selector")
      orca terminal read --terminal "$terminal" --limit "$lines" --json |
        node -e 'const fs=require("fs"); const o=JSON.parse(fs.readFileSync(0,"utf8")); const t=o.result?.terminal?.tail || []; process.stdout.write(t.join("\n") + (t.length ? "\n" : ""));'
      ;;
  esac
}

fm_backend_send_text() {
  local selector=$1 backend target text
  shift
  text="$*"
  backend=$(fm_backend_for_selector "$selector")
  case "$backend" in
    tmux)
      target=$(fm_backend_tmux_resolve "$selector")
      tmux send-keys -t "$target" -l "$text"
      case "$text" in /*) sleep 1.2 ;; *) sleep 0.3 ;; esac
      tmux send-keys -t "$target" Enter
      ;;
    orca)
      target=$(fm_backend_orca_terminal "$selector")
      orca terminal send --terminal "$target" --text "$text" --enter --json >/dev/null
      ;;
  esac
}

fm_backend_send_key() {
  local selector=$1 key=$2 backend target
  backend=$(fm_backend_for_selector "$selector")
  case "$backend" in
    tmux)
      target=$(fm_backend_tmux_resolve "$selector")
      tmux send-keys -t "$target" "$key"
      ;;
    orca)
      target=$(fm_backend_orca_terminal "$selector")
      case "$key" in
        Enter|Return) orca terminal send --terminal "$target" --enter --json >/dev/null ;;
        Escape|Esc|C-c) orca terminal send --terminal "$target" --interrupt --json >/dev/null ;;
        *) orca terminal send --terminal "$target" --text "$key" --json >/dev/null ;;
      esac
      ;;
  esac
}

fm_backend_json_first() {
  local expr=$1
  node -e '
const fs=require("fs");
const o=JSON.parse(fs.readFileSync(0,"utf8"));
const paths=process.argv[1].split(",");
for (const path of paths) {
  let v=o;
  for (const part of path.split(".")) v = v && v[part];
  if (v !== undefined && v !== null && v !== "") { console.log(v); process.exit(0); }
}
process.exit(1);
' "$expr"
}
