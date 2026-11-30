---
"@moonwell-fi/moonwell-sdk": patch
---

Fetch each governance proposal description from IPFS once per CID. `getProposals` resolves `ipfs://` descriptions in parallel, and proposals that share a CID each started their own gateway request because the cache only filled after a fetch finished. The cache now holds the in-flight request, so concurrent lookups of the same CID share it (28 Pinata requests become 23 on moonwell.fi's homepage). A failed fetch is dropped from the cache so the next call retries, and unresolved descriptions still keep their `ipfs://` URI.
