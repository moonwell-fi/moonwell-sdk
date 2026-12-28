---
name: linear-task-discovery
description: Find the Linear task behind a request and keep it linked to the branch and PR. Use at the start of a non-trivial change, bug investigation or refactor, and before creating a branch or opening a PR.
---

# Linear task discovery

A duplicate task hides progress from whoever filed the original: Slack previews and followers only
see the original. So find it first, and attach to it. Skip this for code questions, typos and local
setup problems.

## Before coding

1. **Search** with 3-6 keywords from the request (for a bug: the error text, the screen, the action).
   Look at the user's own tasks first, then the whole workspace. Retry once with looser words.
2. **One clear match:** read it with its comments and use it as the scope. If the request
   contradicts it, say so before coding. **Several:** list them and ask. **None:** ask whether to
   create one or go without; don't create it on your own.
3. **Never create a sibling** ("review", "QA", "follow-up") of a task that exists. A new task is for
   scope that doesn't fit the original; link it as related.
4. **Branch:** use the branch name Linear gives. Don't rename a branch that is pushed or has a PR.

## When the PR opens

1. Put the identifier (`MOO-123`) in the PR title or description. That is what links the two.
2. If the branch or a commit also carries the identifier, move the task to the team's review status
   (skip it if the team has none) and comment `PR opened: <url>`. If only the description mentions
   it, ask first.
3. Tell the user which task was linked and what changed on it.
