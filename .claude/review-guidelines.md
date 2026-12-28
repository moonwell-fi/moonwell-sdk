# PR review guidelines

For a review before the push, by an agent or a person. James (`james-saint`) reviews the PR on GitHub.

When asked to review a PR, follow this checklist:

1. Bugs, logic errors, edge cases
2. Public API impact — anything renamed, removed, or made stricter is a breaking change for consumers. Confirm a Changeset captures it.
3. Test coverage for changed code (and that new tests are added to `test/vitest.config.ts` include)
4. Build artifact health: does `pnpm build && pnpm test:build` still pass?
5. Adherence to project conventions (see Code Conventions in `AGENTS.md`)

Use this output structure:

## Summary

One-paragraph description of what the PR does, with attention to whether it changes the public API.

## Issues

Categorise as 🔴 Critical, 🟡 Major, or 🔵 Minor. Include file path and line numbers.

For each issue with a concrete fix, include a "Suggested prompt" fenced code block (` ```text `) the developer can paste into a coding agent. Reference exact file paths and describe the change precisely — no raw diffs.

## Positive observations

Call out good patterns or improvements.

## Suggestions

Optional improvements that are not blocking. Include a suggested prompt for each.

Be constructive, specific, and concise.
