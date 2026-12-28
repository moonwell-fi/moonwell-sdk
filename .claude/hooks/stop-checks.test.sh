#!/bin/bash
# Exercises stop-checks.sh in a throwaway repository, with stubs for Biome (fails on `LINT`) and
# tsc (fails on `TYPE`).
HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/stop-checks.sh"
ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
pass=0; fail=0

cd "$ROOT" || exit 1
git init -q -b main
mkdir -p node_modules/.bin src
echo node_modules > .gitignore
printf '#!/bin/bash\necho run >> node_modules/runs\n! grep -rn LINT src\n' > node_modules/.bin/biome
printf '#!/bin/bash\n! grep -rn TYPE src\n' > node_modules/.bin/tsc
chmod +x node_modules/.bin/*
echo 'export const a = 1' > src/a.ts
git add . && git -c user.name=t -c user.email=t@example.com commit -qm base
git update-ref refs/remotes/origin/HEAD HEAD

run_case() { # <name> <expected exit> <expected text> [stop_hook_active]
  local out code
  out="$(echo "{\"stop_hook_active\":${4:-false}}" | CLAUDE_PROJECT_DIR="$ROOT" bash "$HOOK" 2>&1)"
  code=$?
  if [[ $code == "$2" && "$out" == *"$3"* ]]; then
    echo "  PASS  $1"; pass=$((pass+1))
  else
    echo "  FAIL  $1 (exit $code, expected $2)"; echo "        output: $out"; fail=$((fail+1))
  fi
}

echo "stop-checks.sh"
echo 'TYPE' > notes.md
run_case "only a non-TypeScript file changed" 0 ""
echo 'export const b = 1' > src/b.ts
run_case "a clean change passes" 0 ""
before="$(wc -l < node_modules/runs)"
run_case "nothing new since the last pass" 0 ""
[[ "$(wc -l < node_modules/runs)" == "$before" ]] && echo "  PASS  and it didn't run again" && pass=$((pass+1)) || { echo "  FAIL  it ran again"; fail=$((fail+1)); }
echo 'LINT' > src/b.ts
run_case "a Biome error blocks" 2 "Biome:"
echo 'TYPE' > src/b.ts
run_case "a type error blocks" 2 "Typecheck:"
run_case "it blocks once per turn" 0 "" true
touch next.config.mjs
run_case "Next without next-env.d.ts skips the typecheck" 0 ""
touch next-env.d.ts
echo 'TYPE again' > src/b.ts
run_case "Next with next-env.d.ts runs it" 2 "Typecheck:"

echo
echo "  $pass passed, $fail failed"
exit $fail
