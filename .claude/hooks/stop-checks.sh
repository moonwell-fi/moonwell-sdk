#!/bin/bash
# Stop hook: Claude doesn't finish a turn while Biome or the typecheck fails on this branch's changes
# (committed or not). Tests, the build and the quality gate stay for before the push and CI.
#
# - Only runs when a TypeScript or JSON file changed (a deleted one counts: something may still
#   import it), and not again until something changes.
# - Blocks once per turn (`stop_hook_active`), so a failure Claude can't fix never loops.
# - Skips the typecheck when the checkout can't run it: no node_modules, or no `next-env.d.ts`
#   (Next generates it on `dev` or `build`; without it every image import is an error).
set -uo pipefail

input="$(cat)"
[[ "$(jq -r '.stop_hook_active // false' <<<"$input")" == "true" ]] && exit 0

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
bin=node_modules/.bin
[[ -x $bin/biome && -x $bin/tsc ]] || exit 0
default="$(git rev-parse --verify -q origin/HEAD)" || exit 0
base="$(git merge-base HEAD "$default")" || exit 0

# Biome gets the TypeScript files that still exist. Agent and editor settings (dot folders) don't count.
changed=false files=() present=()
while IFS= read -r file; do
  changed=true
  [[ -f "$file" ]] || continue
  present+=("$file")
  [[ "$file" == *.json ]] || files+=("$file")
done < <({ git diff --name-only --no-renames "$base"; git ls-files --others --exclude-standard; } | grep -E '\.(ts|tsx|mts|json)$' | grep -v '^\.' | sort -u)
$changed || exit 0

typecheck=true
compgen -G 'next.config.*' >/dev/null && [[ ! -f next-env.d.ts ]] && typecheck=false

# `typecheck` is part of the state, so a pass without it doesn't count once it can run.
stamp="$(git rev-parse --git-dir)/stop-checks-passed"
state="$({ echo "$base $typecheck"; git diff "$base"; cat /dev/null ${present[@]+"${present[@]}"}; } | shasum)"
[[ "$(cat "$stamp" 2>/dev/null)" == "$state" ]] && exit 0

failures=""
if ((${#files[@]})); then
  output="$($bin/biome check --diagnostic-level=error --no-errors-on-unmatched "${files[@]}" 2>&1)" ||
    failures+="Biome:"$'\n'"$(tail -40 <<<"$output")"$'\n\n'
fi
if $typecheck; then
  output="$($bin/tsc --noEmit 2>&1)" || failures+="Typecheck:"$'\n'"$(head -30 <<<"$output")"$'\n'
fi

if [[ -z "$failures" ]]; then
  echo "$state" >"$stamp"
  exit 0
fi
{
  echo "Checks fail on this branch. Fix what your change caused; if a failure isn't yours or can't be fixed now, tell the user."
  echo
  printf '%s' "$failures"
} >&2
exit 2
