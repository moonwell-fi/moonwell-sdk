---
"@moonwell-fi/moonwell-sdk": patch
---

Fetch each governance proposal description from IPFS once per CID. `getProposals` resolves `ipfs://` descriptions in parallel, and proposals that share a CID each started their own gateway request because the cache only filled after a fetch finished. The cache now holds the in-flight request, so concurrent lookups of the same CID share it: one request per unique CID instead of one per proposal. A failed fetch is dropped from the cache so the next call retries, and unresolved descriptions still keep their `ipfs://` URI. A failed CID is reported once through `console.warn` instead of once per proposal, and through `onError` once per chain among the proposals that share it, with that chain's proposal ids in `items`.
