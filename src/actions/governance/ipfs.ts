import type { Environment } from "../../environments/index.js";
import { getWithRetry } from "../axiosWithRetry.js";
import type { ApiProposal } from "./governor-api-client.js";

const PINATA_GATEWAY = "https://d4529a05.mypinata.cloud/ipfs";

// IPFS content is content-addressed, so a per-hash result is immutable and the
// cache lives for the process lifetime — no TTL needed. Repeated getProposals()
// calls in the same Node/browser session reuse the resolved markdown.
//
// The cache holds the in-flight promise, not just the result: several proposals
// can point at the same CID, and resolveIpfsDescriptions fetches them all in
// parallel, so caching only on success meant one gateway request per proposal
// instead of per CID (MOO-968). A rejected fetch is evicted so a later call
// retries instead of replaying the failure.
const ipfsContentCache = new Map<string, Promise<string>>();

/**
 * Strip the `ipfs://` prefix from an indexer-supplied URI. Returns null for
 * anything that isn't an IPFS URI (including empty strings and undefined),
 * which lets callers skip the fetch with a single check.
 */
export const parseIpfsHash = (uri: string | undefined): string | null => {
  if (!uri) return null;
  return uri.match(/^ipfs:\/\/(.+)$/)?.[1] ?? null;
};

/**
 * Fetch a single IPFS resource via the Pinata gateway. Cached by hash;
 * concurrent calls for the same hash share one request.
 *
 * `responseType: "text"` disables axios's default JSON auto-parse so we keep
 * the markdown body verbatim. We additionally reject non-string responses so
 * an HTML error page or JSON payload doesn't poison the cache as
 * `"[object Object]"` — the caller's per-proposal catch keeps the `ipfs://`
 * URI in place when that happens.
 */
export const fetchIpfsContent = (hash: string): Promise<string> => {
  const cached = ipfsContentCache.get(hash);
  if (cached !== undefined) return cached;

  const request = (async () => {
    const response = await getWithRetry<string>(`${PINATA_GATEWAY}/${hash}`, {
      responseType: "text",
    });
    if (typeof response.data !== "string") {
      throw new Error(
        `[fetchIpfsContent] non-string body for hash=${hash} (typeof=${typeof response.data})`,
      );
    }
    return response.data;
  })();
  ipfsContentCache.set(hash, request);
  request.catch(() => {
    if (ipfsContentCache.get(hash) === request) ipfsContentCache.delete(hash);
  });
  return request;
};

/**
 * For every proposal whose `description` is an `ipfs://` URI, fetch the
 * underlying markdown from Pinata and replace `description` in place. All
 * fetches run in parallel, one per unique CID.
 *
 * Failures are logged via console.warn AND surfaced through
 * `env.onError` (matching the convention used by `getProposalsOnChainData` /
 * `readCrossChainQuorums`): one warning per failed CID, and one `onError` per
 * chain among the proposals sharing it, with that chain's proposalIds in
 * `items` (ids can repeat across chains). Then swallowed: the `ipfs://` URI is left untouched
 * so consumers can detect (e.g. via `description.startsWith("ipfs://")`) and
 * render a fallback. The bulk call never rejects, so a single bad pin doesn't
 * kill `getProposals()` for everyone.
 */
export const resolveIpfsDescriptions = async (
  proposals: ApiProposal[],
  env: Environment,
): Promise<void> => {
  const proposalsByHash = new Map<string, ApiProposal[]>();
  for (const proposal of proposals) {
    const hash = parseIpfsHash(proposal.description);
    if (!hash) continue;
    const sharing = proposalsByHash.get(hash);
    if (sharing) sharing.push(proposal);
    else proposalsByHash.set(hash, [proposal]);
  }

  await Promise.all(
    [...proposalsByHash].map(async ([hash, sharing]) => {
      try {
        const description = await fetchIpfsContent(hash);
        for (const proposal of sharing) proposal.description = description;
      } catch (error) {
        // One request failed: one warning, however many proposals share it, and
        // one report per chain, so each report names its chain's proposals.
        const proposalIdsByChain = new Map<number, string[]>();
        for (const { chainId, proposalId } of sharing) {
          const ids = proposalIdsByChain.get(chainId);
          if (ids) ids.push(String(proposalId));
          else proposalIdsByChain.set(chainId, [String(proposalId)]);
        }
        const affected = [...proposalIdsByChain]
          .map(([chainId, ids]) => `${chainId}:${ids.join(",")}`)
          .join(" ");
        console.warn(
          `[resolveIpfsDescriptions] failed to fetch hash=${hash} (proposals by chain ${affected}):`,
          error,
        );
        for (const [chainId, proposalIds] of proposalIdsByChain) {
          env.onError?.(error, {
            source: "governance-ipfs-description",
            chainId,
            items: proposalIds,
          });
        }
      }
    }),
  );
};
