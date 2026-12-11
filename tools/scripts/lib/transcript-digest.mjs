import { createHash } from "node:crypto";
import { canonicalJson } from "./client-release-artifact-digest/helpers.mjs";

export function transcriptDigest({ redaction, review, provenance: { humanReviewed, ...provenance }, ...content }) {
  // Review attestations are applied after the redacted capture is hashed.
  return `sha256:${createHash("sha256").update(canonicalJson({ ...content, provenance })).digest("hex")}`;
}
