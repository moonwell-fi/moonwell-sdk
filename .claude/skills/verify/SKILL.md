---
name: verify
description: Check an SDK change the way a consumer gets it, by building the package, validating its exports and reading live data through the build. Use after changing anything under src/ before calling the change done.
---

# Verify a change

The tests import the source. Consumers import the build, so check that too. Everything here only
reads: the SDK needs no wallet or key.

## 1. Tests and types

```bash
pnpm typecheck
```

```bash
pnpm test
```

Some tests read live data (Base, OP Mainnet, the Morpho and Lunar APIs). When one fails, rerun that file alone
before blaming the change or the network. A new test file only runs once it is in the `include`
list of `test/vitest.config.ts`.

## 2. The package

```bash
pnpm build && pnpm test:build
```

`publint` and `attw` must report no problems.

## 3. Call what changed, from the build

Run it from the repo root, with the action you changed instead of `getMarkets`:

```bash
node --input-type=module -e '
const { createMoonwellClient } = await import("./src/_esm/index.js");
const client = createMoonwellClient({ networks: { base: { rpcUrls: ["https://mainnet.base.org"] } } });
const markets = await client.getMarkets({ chainId: 8453 });
console.log(markets.length, markets.slice(0, 3).map((m) => [m.marketKey, m.totalSupplyUsd]));'
```

Check the values, not only that it ran: compare with moonwell.fi or a block explorer, and look for
zeros, missing markets and amounts off by a power of ten. Then load the CommonJS build:

```bash
node -e 'console.log(Object.keys(require("./src/_cjs/index.js")))'
```

## 4. What consumers will notice

A changed export, type or default needs a changeset, and a removed or stricter one is breaking. The
pre-commit hook only catches some of these.

Report what you ran, what passed, and what you didn't check.
