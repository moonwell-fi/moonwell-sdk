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

clean() { git reset -q --hard && git clean -fdq; }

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
echo next-env.d.ts >> .git/info/exclude
touch next-env.d.ts
run_case "the same change is checked once next-env.d.ts exists" 2 "Typecheck:"
clean

# From here the base has a type error that only shows when tsc runs.
echo 'TYPE' > src/uses-a.txt
git add . && git -c user.name=t -c user.email=t@example.com commit -qm "error in the base"
git update-ref refs/remotes/origin/HEAD HEAD
git rm -q src/a.ts
run_case "a deleted module runs the typecheck" 2 "Typecheck:"
clean
git mv src/a.ts src/a.txt
run_case "so does a rename out of TypeScript" 2 "Typecheck:"
clean
echo '{}' > tsconfig.json
run_case "so does a tsconfig.json change" 2 "Typecheck:"
clean
mkdir .claude && echo '{}' > .claude/settings.json
run_case "agent settings don't" 0 ""

echo
echo "  $pass passed, $fail failed"
exit $fail
