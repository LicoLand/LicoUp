import { createPrivateKey, createPublicKey, sign } from "node:crypto";
import { canonicalJson } from "./lib/client-release-artifact-digest/helpers.mjs";

const roles = [
  ["offline-root", "LICO_UPDATE_OFFLINE_ROOT_KEY"],
  ["online-channel-stable", "LICO_UPDATE_ONLINE_SIGNING_KEY"],
];

export function validateUpdateKeys(document) {
  if (!document?.keys || typeof document.keys !== "object" || Array.isArray(document.keys)) {
    throw new Error("Invalid update key document");
  }
  const keys = new Map();
  for (const [id, entry] of Object.entries(document.keys)) {
    const raw = typeof entry === "string" ? entry :
      entry && Object.keys(entry).join() === "publicKey" ? entry.publicKey : null;
    if (!/^[A-Za-z0-9._-]{1,128}$/u.test(id) || typeof raw !== "string" ||
        Buffer.from(raw, "base64").length !== 32 || Buffer.from(raw, "base64").toString("base64") !== raw ||
        keys.has(raw)) throw new Error("Invalid or duplicate update public key");
    keys.set(raw, id);
  }
  for (const [role] of roles) {
    if (![...keys.values()].some((id) => matchesRole(id, role))) throw new Error("Missing update key role");
  }
  return keys;
}

function matchesRole(id, role) {
  return id === role || id?.startsWith(`${role}-`);
}

// The client verifies both roles over the *same* sorted UTF-8 JSON document,
// before the signatures array is added. There is no separate delegation payload.
export function signClientRelease({ releaseTrack, version, tag, repository, artifact }, publicKeys, env) {
  const trusted = validateUpdateKeys(publicKeys);
  const signers = roles.map(([role, variable]) => {
    let privateKey;
    try {
      privateKey = createPrivateKey(env[variable]);
    } catch {
      throw new Error(`Missing or invalid ${role} signing key`);
    }
    if (privateKey.asymmetricKeyType !== "ed25519") throw new Error("Ed25519 signing key required");
    const { x } = createPublicKey(privateKey).export({ format: "jwk" });
    const keyId = trusted.get(Buffer.from(x, "base64url").toString("base64"));
    if (!matchesRole(keyId, role)) throw new Error(`Untrusted ${role} signing key`);
    return { keyId, privateKey };
  });
  const body = {
    schemaVersion: "v0.0.1:client-update:manifest-2",
    releaseTrack,
    releaseTrackPolicy: { offlineRootKeyId: signers[0].keyId, onlineSigningKeyId: signers[1].keyId },
    releases: [{
      version, minimumSupportedVersion: "0.0.0", classification: "optional",
      releaseNotesUrl: `https://github.com/${repository}/releases/tag/${tag}`,
      migrationNotes: [], migrationFrontier: { domains: [] }, artifacts: [artifact],
    }],
  };
  const bytes = Buffer.from(canonicalJson(body), "utf8");
  return { ...body, signatures: signers.map(({ keyId, privateKey }) => ({
    keyId, algorithm: "Ed25519", signature: sign(null, bytes, privateKey).toString("base64"),
  })) };
}
