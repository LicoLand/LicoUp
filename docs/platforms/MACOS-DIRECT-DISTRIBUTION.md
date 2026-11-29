# macOS direct-distribution compliance

[简体中文](MACOS-DIRECT-DISTRIBUTION.zh-CN.md)

This document covers only direct distribution outside the Mac App Store. The
repository does not claim that a release is complete until the final artifact
has passed real signing, notarization, stapling, and Gatekeeper verification.
The Mac App Store target remains blocked because its sandbox, process, update,
and submission model is a different product boundary.

## Apple requirements and repository controls

| Requirement | Repository control | Current status |
| --- | --- | --- |
| Use `Developer ID Application` for an app distributed outside the Mac App Store | The local platform-channel coordinator verifies the certificate type, team, application identifier, and profile authorization before packaging | Implemented; real release proof pending |
| Sign every executable, enable Hardened Runtime, include a secure timestamp, and omit `get-task-allow` | Nested code is inventoried and signed before the outer app; post-sign checks require Developer ID, runtime, timestamp, bounded entitlements, and exact nested-code closure | Implemented; real release proof pending |
| Submit Developer ID software to Apple notarization and staple the ticket | The app and final DMG are submitted with `notarytool`, stapled, revalidated, and assessed with `spctl`; a failure prevents the ready manifest | Implemented; real release proof pending |
| Request only resources the macOS app actually needs, and only when the current user action needs them | Camera purpose strings stay out of the macOS target. Automatic discovery probes only the Agent Scan Path Manifest, does not execute third-party Agent binaries at launch, resolves home from the environment (including firmlink-equivalent home paths), and classifies personal library roots, photo/music libraries, network volumes, iCloud containers, and other-app containers lexically without stating them. Token usage waits until Monitoring is opened. Opening an Agent's conversation interface may still read that Agent's own store | Implemented |
| Accurately disclose privacy behavior and bundled SDK practices | `PrivacyInfo.xcprivacy` and the bilingual privacy policy are inserted only into the macOS app/DMG release path. The manifest declares no tracking or project-operated collection and records the evidenced File Timestamp, System Boot Time, and User Defaults required-reason API uses | Implemented; must be re-audited when dependencies or data flows change |
| Protect users from changed or substituted update code | A macOS update must match the installed app's exact Developer ID designated requirement and team and pass code-signing, Hardened Runtime, timestamp, stapled-ticket, and Gatekeeper checks before replacement; the replacement script repeats the checks | Implemented; real update proof pending |
| Take responsibility for distributed code and dependencies | LicoUp no longer downloads, installs, updates, rolls back, or synchronizes skills. It only discovers local skills and can move a selected local directory to the system Trash. The release bundles the AGPL license, project notice, Flutter/Dart notices, and a target-filtered inventory plus available license texts from the locked Rust dependency graph | Implemented for skills and bundled notices |
| Keep protected credentials out of source and remote publication jobs | Signing and notarization inputs are local-only, secret-like files are rejected by repository gates and Rulesets, and the old GitHub/local-identity macOS archive and install entry points are disabled | Implemented |

## Direct distribution versus the Mac App Store

Apple's App Review Guideline 2.5.2 restricts App Store apps from downloading,
installing, or executing code that changes app functionality. That review rule
is not a substitute for the Developer ID rules used by this direct channel.
LicoUp nevertheless keeps skill delivery out of the product, and the repository
does not present the current process-running, self-update, or optional adapter
model as Mac App Store compatible.

Any optional third-party adapter or collaboration package obtained separately
from LicoUp remains third-party software. It is not made trustworthy by the
LicoUp app's notarization ticket. The publisher remains responsible for code
bundled in or distributed as part of an official LicoUp release, while users
remain responsible for software they independently place in local agent roots.

## Release acceptance boundary

A macOS release is not accepted merely because the scripts or certificates
exist. Acceptance requires one final, unmodified artifact to satisfy all of the
following in a single local release run:

1. Release metadata, privacy manifest, entitlements, certificate, profile, and
   toolchain preflight pass.
2. Every nested executable and the outer app are signed with Developer ID,
   Hardened Runtime, and a secure timestamp.
3. The app is notarized, stapled, and accepted by Gatekeeper.
4. The update ZIP is created only after the accepted app state; the configured
   update command emits unsigned manifest data bound to the release authorization
   digest, and the trusted release signer signs it as the fifth release asset.
5. The final DMG is signed, notarized, stapled, verified, and accepted by
   Gatekeeper.
6. Privacy, license, open-source notice, and third-party notices exist in the
   app resources and readable DMG root.
7. The digest-bound Apple session advances only after each preceding check;
   the public receipt is written only after public download, install, and
   stable-launch verification.

No remote workflow may publish a macOS direct artifact. The local the release plane
engine may upload and publish only the exact mutations in its one immutable
per-release authorization.

## Local custody validation

The sole custody binary is `licoup` inside
`Contents/Helpers/LicoUpCustody.app/Contents/MacOS`, with bundle ID
`land.lico.licoup.custody`. The main app retains `land.lico.licoup`.
The app ships no `Contents/MacOS/licoup` alias; the single signed binary lives in the helper's
executable, preserving existing launch agents and provider token helpers
without rewriting private configuration. Flutter invokes the helper directly
and does not fall back to an external or old sibling binary. The layout and
public alias are owned by `package-client/macos/metadata.mjs` and
`package-client/resource-assembly.mjs` under the desktop scripts directory.

Explicitly authorized local Data Protection validation uses
`npm run client:build -- --platform macos --macos-custody-signing`. Private
inputs are `LICO_MACOS_SIGNING_IDENTITY` (certificate SHA-1),
`LICO_MACOS_APP_IDENTIFIER_PREFIX`, `LICO_MACOS_APP_PROVISIONING_PROFILE`, and
`LICO_MACOS_CUSTODY_PROVISIONING_PROFILE`. The profiles must authorize their
respective application IDs, the shared main-app keychain group, and the selected
certificate. Packaging checks expiration and Developer ID all-device scope,
embeds each profile in its own bundle, and signs nested code before the outer
app with Hardened Runtime. It strictly verifies each signature. Public package
metadata records only the mode and repository-owned helper path.

This mode performs local validation without a secure timestamp, notarization,
publication, or release acceptance. It does not load update-signing or notary
credentials. Ordinary local builds remain ad hoc and do not claim Data
Protection authorization; `--production-entitlements` alone does not grant it.
The release acceptance boundary above remains unchanged. Real validation must
exercise protected synthetic items through both the direct helper and public
CLI alias; a valid signature alone does not prove one-prompt credential
authorization. Existing classic ACLs are never broadened.

Apple documents [app-like provisioning for command-line executables](https://developer.apple.com/documentation/technotes/tn3125-inside-code-signing-provisioning-profiles)
and recommends a [public symlink to the bundled CLI](https://developer.apple.com/forums/thread/836816)
for shared Data Protection keychain access.

## Local authority

Install the private `release-plane` CLI from its standalone checkout first
(`npm install --global .` there), then configure the release authority once on
a release workstation:

```sh
npm run client:release:authority:configure
```

Configuration selects the Developer ID provisioning profile and the names of
the existing signing identity and `notarytool` Keychain profile. The CLI keeps
the profile copy in its permission-bounded authority directory; signing keys,
notarization credentials, and GitHub authentication stay in their owning
secure stores. Public output retains no certificate, account, provider,
credential, raw-output, or local-path value.

Update-manifest signing adds one authorization precondition: export the two
Ed25519 PEM keys into the environment before configuration so the CLI registers
them into the Keychain, then unset them:

```sh
export LICO_UPDATE_OFFLINE_ROOT_KEY=<offline-root-ed25519-pem>
export LICO_UPDATE_ONLINE_SIGNING_KEY=<online-signing-ed25519-pem>
npm run client:release:authority:configure
unset LICO_UPDATE_OFFLINE_ROOT_KEY LICO_UPDATE_ONLINE_SIGNING_KEY
```

A release run with either key missing is blocked at preflight.

An Agent starts one exact release with a single command:

```sh
npm run client:release:macos:publish
```

The command derives the version and build from the version document at the
frozen `release` revision, authorizes once, and follows the release to its
terminal receipt. `npm run client:release:macos` remains the interactive
variant.

Read-only preflight runs before the only authorization prompt. After acceptance,
the CLI launches a detached runner that owns the exact accepted release source, publication gates,
Developer ID package, app and DMG notarization/stapling/Gatekeeper checks, exact asset reconciliation,
publication, anonymous public download, install, and stable launch. It asks no
second question. The final receipt binds the immutable release source,
the five public artifact digests, Apple results, and public installation proof.
The signed update manifest is uploaded with the other assets and verified by
the same anonymous public download.

## Primary Apple references

- [Developer ID certificates](https://developer.apple.com/help/account/certificates/create-developer-id-certificates)
- [Notarizing macOS software before distribution](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
- [Configuring the Hardened Runtime](https://developer.apple.com/documentation/xcode/configuring-the-hardened-runtime)
- [Adding a privacy manifest](https://developer.apple.com/documentation/bundleresources/adding-a-privacy-manifest-to-your-app-or-third-party-sdk)
- [Third-party SDK requirements](https://developer.apple.com/support/third-party-SDK-requirements/)
- [Protecting users from suspicious software](https://developer.apple.com/support/protecting-users-from-suspicious-software/)
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Apple developer agreements and guidelines](https://developer.apple.com/support/terms)
