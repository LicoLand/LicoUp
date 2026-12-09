# Client branch promotion and macOS direct publication

[Documentation index](../README.md) · [简体中文](PROMOTION-GATES.zh-CN.md)

English is normative. The GitHub default branch remains `release`; default-branch
selection is independent from the direction in which verified source is promoted.

## Promotion model

Source moves strictly `nightly` → `stable` → `release`, in that order, and each
step is a fast-forward of the already verified history: no squash, no rebase,
no merge commit. The `release` branch is protected: deletion and
non-fast-forward updates are refused, and the `verify` check must pass on the
promoted revision. `verify` runs on pushes to `nightly`, `release`, and the
`macos-*-release-candidate` branches, so a revision promoted through the train
carries a fresh green check with it.

Push each promotion from a clean local checkout only after pre-push verification
of the exact ref updates. Rulesets, required check names, and the default branch are
not changed during a release cut. Once a snapshot is cut, do not promote a
later `nightly` tip into the same in-flight publication.

## Local macOS installation

Stage the pinned LicoUp-CLI sidecar and install the desktop client with:

```sh
npm run client:stage:cli
npm run client:install:macos -- --launch
```

The installer builds the macOS bundle, ad-hoc signs every bundle layer,
replaces `/Applications/LicoUp.app`, and smoke-checks the installed custody
helper against a throwaway data home. `LICOUP_CLI_BIN` pins an explicit CLI
binary; without it the sibling LicoUp-CLI checkout is rebuilt in release mode
so the installed app never bundles a stale sidecar. Installation preserves
personal histories, settings, keys, and other user data.

## Source publication

The source release for the exact `release` revision is prepared locally, never
by a hosted workflow: `git archive` of the frozen revision with its `.sha256`
companion, then the tag `v{version}` and the GitHub Release
`LicoUp {version}` whose body binds `apple-release-source:v1:{revision}`.
Upload both source assets from the clean local `release` checkout after all
gates pass. No remote workflow builds, signs, notarizes, or uploads artifacts.

## macOS direct-distribution artifacts

Nightly uses `tools/release-plane/macos-direct-arm64-nightly.json` on `nightly`
and the fixed `nightly` prerelease. Stable uses
`tools/release-plane/macos-direct-arm64.json` on `release` and immutable
`v{version}` tags. Both update manifests identify the track and the migration
frontier embedded in the client. A Nightly installation can move to Stable
only for a strictly newer, non-prerelease version.

Run the repository preflight and tests on the frozen revision:

```sh
node tools/scripts/macos-release/gate-source.mjs
node tools/scripts/macos-release/gate-release-policy.mjs
node --test tools/scripts/macos-release/release.test.mjs
```

Before building or signing, require `verify` to pass on that exact revision
on the track's candidate branch (`macos-release-candidate` for Stable,
`macos-nightly-release-candidate` for Nightly). Sign nested executables first
and then `LicoUp.app` with Developer ID, Hardened Runtime, and a secure
timestamp. Notarize, staple, and check the app with Gatekeeper before creating
the update ZIP. Sign the final DMG, notarize and staple it, and require it to
pass Gatekeeper as well.

`tools/scripts/macos-release/write-update-manifest.mjs` checks the offline-root
and online-channel Ed25519 keys against `tools/client-update-public-keys.json`
and signs the manifest covering the update ZIP. Publish exactly five macOS assets:

- `LicoUp-macos-arm64.dmg` and `LicoUp-macos-arm64.dmg.sha256`
- `LicoUp-macos-arm64-update.zip` and `LicoUp-macos-arm64-update.zip.sha256`
- `LicoUp-update-manifest.json`

Stop on an asset conflict; do not replace a public file. Verify all five
digests by anonymous download, then install and confirm a stable launch.
Only then delete the candidate branch; do not merge it. Record the frozen
revision, digests, Apple results, and install and launch checks in the receipt.
Exclude credentials, account and device identifiers, machine paths, raw command
output, and runtime data.

## Independent package assets

`tools/client-release-package-set.json` declares the first-party package set:
each entry names the package source and the release payload role its own asset
would be published as. The release contract tests enumerate the committed
package directories and the declared sources so the set stays complete by
construction on both sides of the client/component split. Package payloads are
prepared and published in their own authorized step; they are not part of the
client release draft above, and nothing in the client build signs or publishes
them.
