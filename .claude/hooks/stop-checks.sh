#!/bin/bash
# Stop hook: Claude doesn't finish a turn while Biome or the typecheck fails on this branch's changes
# (committed or not). Tests, the build and the quality gate stay for before the push and CI.
#
# - Only runs when a TypeScript file changed, and not again until something changes.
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

files=()
while IFS= read -r file; do
  [[ -f "$file" ]] && files+=("$file")
done < <({ git diff --name-only "$base"; git ls-files --others --exclude-standard; } | grep -E '\.(ts|tsx|mts)$' | sort -u)
((${#files[@]})) || exit 0

stamp="$(git rev-parse --git-dir)/stop-checks-passed"
state="$({ echo "$base"; git diff "$base"; cat "${files[@]}"; } | shasum)"
[[ "$(cat "$stamp" 2>/dev/null)" == "$state" ]] && exit 0

failures=""
output="$($bin/biome check --diagnostic-level=error --no-errors-on-unmatched "${files[@]}" 2>&1)" ||
  failures+="Biome:"$'\n'"$(tail -40 <<<"$output")"$'\n\n'
if ! compgen -G 'next.config.*' >/dev/null || [[ -f next-env.d.ts ]]; then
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
