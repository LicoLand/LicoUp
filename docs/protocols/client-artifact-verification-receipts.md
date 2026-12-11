# Client Artifact Consumer Verification Receipts

[Documentation](../README.md)

This receipt records what consumers can verify about macOS direct-distribution
artifacts. The release configuration and the repository's verification scripts
in `tools/scripts/macos-release/` define the contract.

## Declared contract

`tools/release-plane/macos-direct-arm64.json` (schema `apple-release.config.v1`)
specifies:

- the accepted source (`origin/release`), its required `verify` check on the
  frozen source revision, and the version document (`tools/client-version.json`);
- the source and promotion policy gates;
- the build command, the resulting `LicoUp.app`, and the distribution
  materials (license, notice, privacy policy) that ship inside the DMG;
- the Apple target (`macos-direct-arm64`), bundle identifier, production
  entitlements, privacy manifest, and DMG name;
- the GitHub repository, tag, and release name templates;
- the update manifest command and the exact public artifact set.

## Gates and policy suite

Two side-effect-free gates run before any packaging:

```bash
node tools/scripts/macos-release/gate-source.mjs
node tools/scripts/macos-release/gate-release-policy.mjs
```

`gate-source.mjs` runs the source guard, derives the product identity,
requires a digest-pinned LicoUp-CLI release
(`tools/licoup-cli-release.json`), and validates the update public keys
(`tools/client-update-public-keys.json`).

`gate-release-policy.mjs` asserts, for both the stable and nightly profiles,
that production entitlements carry the exact application identifier and
keychain access group, that library validation is never disabled, that debug
entitlements stay out of every build, that local entitlements carry no
application identifier, and that the privacy manifest declares no tracking,
no tracking domains, and no collected data types.

The policy and negative test suite runs with:

```bash
node --test tools/scripts/macos-release/release.test.mjs
```

It exercises bundle metadata stamping, the portable manifest, custody helper
verification, and update manifest signing for both release tracks against
synthetic fixtures. The suite writes only to temporary directories and never
touches the Keychain, notarization credentials, or GitHub.

## Verification boundary

The accepted local-install boundary is:

| Target | Required local evidence | Publication boundary |
| --- | --- | --- |
| `macos-direct-arm64` | A locally produced DMG and update ZIP bind source, version, build, and exact `.app` digest; every nested executable and the outer app pass Developer ID, Hardened Runtime, secure-timestamp, notarization-ticket, and Gatekeeper checks; the updater requires the exact installed designated requirement and team before replacement | Local-only Developer ID channel; no remote workflow builds, signs, notarizes, or publishes artifacts. Mac App Store submission is not authorized by this receipt |

Android and iOS artifact receipts are owned by the sibling LicoUp-Android and
LicoUp-iOS repositories; this receipt surface does not select mobile targets.

## Receipt hygiene

The release receipt binds the immutable release source, the five
public artifact digests, Apple notarization and Gatekeeper results, and the
anonymous public download, install, and stable launch proof. Public output
excludes absolute paths, runtime or device identity, device model, signing
identity, key material, certificates, and raw command output.

The signed update manifest is produced by the configured update command
(`tools/scripts/macos-release/write-update-manifest.mjs`) with the offline-root
and online-channel Ed25519 roles verified against `tools/client-update-public-keys.json`.
Like the other four assets, the manifest is downloaded anonymously and its
digest is checked against the receipt.
