#!/usr/bin/env bash
# Pin the generated crewmate brief tooling protocol so high-leverage local tools
# stay in every new scout and ship task brief.
set -u

# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

TMP_ROOT=$(fm_test_tmproot fm-brief-tooling)

test_ship_and_scout_briefs_include_tooling_protocol() {
  local home ship scout
  home="$TMP_ROOT/home"
  mkdir -p "$home/data" "$home/state"

  FM_HOME="$home" "$ROOT/bin/fm-brief.sh" ship-a app >/dev/null \
    || fail "ship brief scaffold failed"
  FM_HOME="$home" "$ROOT/bin/fm-brief.sh" scout-a app --scout >/dev/null \
    || fail "scout brief scaffold failed"

  ship="$home/data/ship-a/brief.md"
  scout="$home/data/scout-a/brief.md"
  for brief in "$ship" "$scout"; do
    assert_grep '# Tooling protocol' "$brief" "brief missing tooling section: $brief"
    assert_grep 'Morph/WarpGrep' "$brief" "brief missing Morph/WarpGrep search guidance: $brief"
    assert_grep 'Morph Fast Apply' "$brief" "brief missing Fast Apply edit guidance: $brief"
    assert_grep '/Users/johncurtis/projects/ai-artifacts' "$brief" "brief missing local docs cache guidance: $brief"
    assert_grep 'mcp__filesystem-with-morph__warpgrep_codebase_search' "$brief" "brief missing Claude Morph search tool name: $brief"
    assert_grep 'mcp__morph_mcp__codebase_search' "$brief" "brief missing Codex Morph search tool name: $brief"
  done
  pass "fm-brief: ship and scout briefs include tooling protocol"
}

test_ship_and_scout_briefs_include_tooling_protocol

