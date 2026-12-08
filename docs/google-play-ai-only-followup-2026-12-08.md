# Google Play AI-only follow-up — 2026-12-08

This note records repository work performed after the prior source-level readiness review. It deliberately separates verified repository evidence from external/manual release gates.

## Current branch checkpoint

- Repository: `sakurasemaika-creator/NIARIM`
- Branch: `dev_branch`
- Follow-up commit: `d80a4f676ea9dc9923c64bb0831dee9e9f85900f`
- The commit changes only `.github/workflows/community-youtube-android-build.yml`.

## CI failure investigation and correction

The earlier Community YouTube official player Android build failed in CMake before compiling the app. The exact error was:

`speech.cpp submodule missing; run git submodule update --init --recursive`

The workflow used `actions/checkout@v4` without enabling submodule checkout, although the native Android CMake project requires the pinned `android/third_party/speech.cpp` submodule declared in `.gitmodules`.

Correction committed on `dev_branch`:

- Set `submodules: recursive` on the workflow checkout.
- Set `persist-credentials: false` because the build needs read-only source checkout and does not need to persist the checkout token.

A fresh workflow run was created by the push:

- Run ID: `48034758625`
- Workflow: Community YouTube official player Android build
- At the last observation, checkout, Java setup, Flutter setup and locked dependency resolution had passed; the Android APK compilation step was still running.
- The full workflow completed successfully in [run 48034758625](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48034758625): Android debug APK compilation passed, Flutter analysis passed, and all 15 targeted player privacy / Shorts tests passed. The run also completed its post-job cleanup successfully.

## Existing static compliance evidence

The latest previously inspected compliance scan was run `48008140682` on commit `c2965d05391aaf38a64b150302d753be1d502000`, not on the follow-up commit above. It reported:

- App-store-compliance: 0 Critical, 6 High, 3 Medium; the Data safety declaration remained a real Play Console task and the documented source-level matches were triaged separately.
- Playcheck: 0 Critical, 0 Warning, one INFO-only MC001 finding for the exported launcher activity.
- NIARIM-specific release basics: 27/27 passed.
- Manual review attestations: 0/7 completed.

This scan was rerun against the follow-up commit and completed successfully in [run 48036487936](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48036487936): 0 Critical, 6 High and 3 Medium in app-store-compliance; 0 Critical, 0 Warning and one INFO-only MC001 in playcheck; NIARIM release basics 27/27. The High/Medium triage and applicability qualifications are recorded in google-play-scan-triage.md. The 27/27 result is not a Google Play approval or a substitute for Play Console declarations.

## AI-completable work still in scope

The following can continue without physical-device or Play Console access:

- Inspect source and tests for report, block, unblocking, moderation escalation and account-deletion regressions.
- Compare app SDK declarations, backend payloads, privacy policy and Data safety worksheet; record unresolved classification decisions instead of inventing answers.
- Audit public legal/child-safety pages, locale routing, links and repository-to-production deployment evidence.
- Run and repair repository CI checks when failures are reproducible from available source and build logs.
- Keep reviewer documentation and the readiness record synchronized with verified source and CI evidence.

## Human / external gates — intentionally not attested

- Designate the actual individual Child Safety Point of Contact and confirm the monitored contact route and backup coverage.
- Complete Play Console declarations (Data safety, content rating, target audience, ads, app access, IAP and Child Safety Standards where applicable).
- Supply dedicated reviewer credentials through the secure Play Console interface; never commit passwords or owner credentials.
- Complete YouTube OAuth verification and any Google review that requires account-owner action.
- Test release-signed behavior, purchase restoration, account deletion and runtime permissions on real devices / test tracks.
- Verify the final signed AAB and Play pre-launch report.

## Release decision

**Not marked ready for submission.** Source-side work and automated checks are useful evidence, but the manual attestations remain `todo` in `.app-review-readiness.json` until their exact conditions are genuinely verified.


## Additional repository review evidence

- The fresh scan's machine-readable report and raw logs were downloaded and inspected. It confirms 0 critical/error findings, while retaining the non-critical source matches and 0/7 manual attestations.
- The report route and moderation source were reviewed: `POST /reports` authenticates reporters, validates one existing public target, rejects self-reporting, limits report reasons to 1,000 characters, reserves per-reporter quota, and derives the child-safety category only from the explicit `[CSAE]` prefix. Existing unit and DynamoDB Local tests cover the quota and marker behavior.
- Account deletion source and DynamoDB Local test coverage were reviewed: Google identity must be verified, nonce-matched and recent; deletion is queued transactionally; status is checked using a high-entropy receipt; the worker erases linked records. This remains subject to release-device / live-account confirmation.
- Website source review confirmed `/child-safety/` is registered in the Worker route map, included in the SEO page paths and sitemap, and has a seven-locale translation dictionary. Earlier production verification is documented in the readiness materials; this source review does not substitute for a fresh production deployment check.


## Successful player build regression

The Community YouTube official player Android build workflow run `48034758625` completed with conclusion `success` on 2026-12-08. Its logs confirm:

- Debug APK compilation succeeded with the real YouTube WebView dependency.
- `flutter analyze --no-pub --no-fatal-infos` succeeded.
- All 15 targeted tests passed, covering player privacy actions, Shorts YouTube playback, Shorts live state and Home bookmark playback in both SP and PC layouts.
- Recursive checkout fetched both `android/third_party/speech.cpp` and its nested `ggml` submodule.

A separate Google Play compliance workflow run `48037035353` was then triggered by the SDK-inventory workflow change. At the last observation, both the static scan and the new release SDK inventory job were running.


## Android release SDK inventory job status

The compliance workflow was extended to resolve the locked Flutter dependency graph and the Android `releaseRuntimeClasspath`, using the repository's pinned Gradle 9.1.0 and Java 17. The first two attempts were superseded by later branch pushes. Run `48037360396` also completed the static scan successfully, but its SDK inventory job was cancelled while the Gradle dependency task was running; the artifact upload was consequently skipped. **No resolved native SDK versions are claimed from that run.**

The Android project currently pins Android Gradle Plugin 9.0.1, Kotlin Android plugin 2.3.20, Google Services plugin 4.5.0, Firebase BoM 34.19.0, and Gradle wrapper 9.1.0. These are build configuration versions, not a substitute for the resolved release runtime dependency graph. The next uninterrupted compliance run must produce the `niarim-release-sdk-inventory-*` artifact before the native Mobile Ads, Firebase Messaging / Installations and Play Billing versions are transcribed into the Data safety worksheet.

The inventory job is deliberately separate from the static scanner. A successful static scan does not imply that dependency resolution or SDK inventory succeeded.


## Resolved Android release SDK inventory — completed

The uninterrupted SDK inventory job completed successfully in run [48038137504](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48038137504) on commit `25c78f8c74c02c1e668466172a9c8f577712dfb8`. The artifact `niarim-release-sdk-inventory-48038137504` was downloaded and inspected. It contains both the locked Flutter dependency graph and the Gradle `releaseRuntimeClasspath` dependency report.

Resolved native Android versions:

- Google Mobile Ads: `play-services-ads 24.9.0` (Ads API 24.9.0, Ads Identifier 18.0.0, App Set 16.0.1).
- Firebase Cloud Messaging: `firebase-messaging 25.1.3`; Firebase Installations `19.1.2`; Firebase Common `22.2.1` (Firebase BoM 34.19.0).
- Google Play Billing: `billing 8.0.0`.
- Google Sign-In native dependency: `play-services-auth 21.6.0`.
- Ads measurement transitive dependencies: `play-services-measurement-sdk-api 20.1.2` and `play-services-measurement-base 20.1.2`.
- No Firebase Analytics, Firebase Crashlytics or Firebase Performance artifact was present in this resolved runtime graph.

The detailed mapping and cautions are now in `docs/google-play-data-safety-inventory.md`. The dependency report is for `releaseRuntimeClasspath`; it is not a built AAB inspection and library presence alone does not prove a particular data transmission. In particular, Ads measurement dependencies are not Firebase Analytics, and a transitive Play Services Location dependency under Billing is not evidence of NIARIM precise-location collection.

The same run's static scan completed successfully: app-store-compliance v2.5.7 exit 0 (0 Critical / 6 High / 3 Medium), playcheck v0.1.0 exit 0 (0 Critical / 0 Warning / 1 INFO), and NIARIM release basics 27/27. The scan triage is recorded in `docs/google-play-scan-triage.md`.

**Remaining AI-side work:** inspect the release merged manifest / AAB and compare actual configured SDK collection with the inventory; keep the source-level Data Safety worksheet aligned after that check. The AAB and merged-manifest inspection requires a fresh final release build from the current final source state. Do not treat this dependency graph as the final artifact audit.


## Merged release manifest successfully inspected

The Android inventory workflow now also runs :app:processReleaseMainManifest and uploads the merged release manifest without signing. Run [48039276384](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48039276384) completed both jobs successfully on commit 528b892c1612b15b87589596f3c7deeef0d7a162; artifact niarim-release-sdk-inventory-48039276384 was downloaded and inspected.

Important findings:

- The merged manifest targets API 36 (min API 24).
- The Google Mobile Ads merge contributes com.google.android.gms.permission.AD_ID and Android AdServices ID / attribution / topics permissions. This is a real declaration, not a false positive. The Data Safety worksheet now explicitly says not to claim Advertising ID is disabled and to include the Mobile Ads SDK's current disclosed collection/sharing.
- FCM auto-init default is explicitly false; Firebase Analytics collection is explicitly false. Source code only opts into FCM after signed-in notification opt-in and deletes/disables the token on opt-out/sign-out. Device confirmation remains a human gate.
- No coarse or fine location permission appears in the merged manifest.
- MainActivity's exported filters are the launcher and intentional .niashare file import. It has no browsable web deep-link filter. Framework-exported components have explicit platform permissions (FCM send, BIND_REMOTEVIEWS, BIND_JOB_SERVICE, DUMP, Google Sign-In revocation permission).
- allowBackup=false and usesCleartextTraffic=false are present.

The exact permissions and component interpretation are recorded in docs/google-play-data-safety-inventory.md. This is an unsigned merged-manifest inspection, not a final AAB or network-traffic audit. AI-only source and CI tasks can continue, but the final signed artifact, runtime behavior, Play Console declarations and manual attestations remain unverified.


## Merged-manifest guard and latest preflight

The merged-manifest guard was added to the compliance workflow and the signed release build workflow. The first guard run (48040947071) failed because the allowlist used the wrong package name for Google's exported RevocationBoundService. The log identified the actual manifest component and its revocation permission; the allowlist was corrected to the actual class name. No app permission or component was changed to make the check pass.

The corrected guard passed in [run 48041550979](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48041550979) on commit 7862bf4b6ccd857aea00fa6fa7e75c1930f86157. It verified the release merged manifest's API floors, AD_ID / AdServices permission presence, FCM auto-init false, Firebase Analytics collection false, absence of coarse/fine location permissions and BROWSABLE web links, backup/cleartext settings, and all eight exported components including the permission-protected ProfileInstallReceiver.

The same run's compliance scan completed successfully: app-store-compliance v2.5.7 exit 0 (0 Critical / 6 High / 3 Medium), playcheck v0.1.0 exit 0 (0 Critical / 0 Warning / 1 INFO-only MC001 exported MainActivity), and NIARIM release basics 27/27. Manual attestations remain 0/7. The Data Safety mismatch is still a Play Console reconciliation item, not a code-scan failure.

The existing release build workflow was updated so a push changing the manifest guard script also builds the current release APK and AAB with the persistent upload key and production API / OAuth / NIARIM-owned AdMob settings, checks the merged manifest with the same guard, verifies APK/AAB signatures, and uploads short-lived Actions artifacts. Current run [48041551137](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48041551137) is building the signed release candidate; do not claim the AAB is complete until its AAB signature and artifact upload steps finish successfully.


## Signed release AAB verified (2026-12-08)

The signed release build [run 48041551137](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48041551137) completed successfully on commit 7862bf4b6ccd857aea00fa6fa7e75c1930f86157. APK build and `apksigner verify` passed; release AAB build completed (190.4 MB); the release merged-manifest guard passed; `jarsigner -verify` and upload-key SHA-256 fingerprint comparison passed; APK, AAB and R8 reports were uploaded as Actions artifacts. AAB artifact ID 16159067788 (`niarim-release-aab`) is a short-retention CI artifact (expires 2026-12-09 10:49 UTC). Downloaded AAB size is 190,366,544 bytes; its included checksum file verifies locally. SHA-256: `779c8efe5bc9791ddaf5dfacc483ae7e457b437370bccdf037971bd47f10af25`. The signing certificate is `CN=NIARIM Upload Key, OU=Release, O=NIARIM, C=JP`; SHA-256 fingerprint `11:D9:06:3D:97:47:C1:C2:67:E8:F7:AB:7D:C4:BB:67:1C:75:53:B5:3E:8B:28:E5:06:BB:E9:77:BC:56:E9:C5`. CI compares this fingerprint to the certificate in the configured upload keystore, not merely to any self-signed certificate.

The later full preflight [run 48042182379](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48042182379), commit 9e9ed10f11092b6e3106defa219b770b7d24b75b, also completed both jobs successfully. Static compliance remained 0 Critical / 6 High / 3 Medium; Playcheck 0 Critical / 0 Warning / 1 INFO-only; release basics 27/27; manual attestations 0/7. Release SDK inventory and merged manifest were uploaded again.

## Advertising ID decision clarified

Google's official Android Mobile Ads SDK disclosure says Advertising ID collection is optional; the AD_ID permission is not a Play requirement to collect it. The current NIARIM AAB does include AD_ID plus AdServices AD_ID / ATTRIBUTION / TOPICS permissions because the standard Mobile Ads SDK manifest contributes them. The app uses ordinary `AdRequest()` and UMP `canRequestAds()` gating, which is not a global guarantee that Advertising ID collection is disabled for all users. If retaining the current default AdMob configuration, declare the applicable Device or other IDs and advertising purpose. If the product decision is to avoid Advertising ID collection, remove the merged permission and re-verify the AAB; other AdMob data categories may still be collected. No opt-out change was made without product-owner approval.


## AAB archive profile and policy cross-check

Local inspection of the downloaded signed AAB confirmed the embedded checksum file matches the AAB SHA-256. The AAB contains 864 entries; the full upload archive is 181.5 MiB. `BUNDLE-METADATA` accounts for 61.62 MiB compressed (mostly R8 mapping and native debug symbols), which is metadata for diagnostics and is not installed as app payload. A rough ABI-specific sum of compressed base-module entries is 53.32 MiB for arm64-v8a, 62.54 MiB for armeabi-v7a and 52.14 MiB for x86_64, before Play's own optimized generation/compression. These are archive-based estimates, not the official Play Console download-size result. Google Play's current base-module compressed download limit is 500 MB; the actual per-device Play estimate should still be checked in Play Console / bundletool before rollout.

The public privacy policy source was also reviewed: Article 3 discloses AdMob's Advertising ID / App Set ID, IP address, app interactions, diagnostics, third-party sharing and TLS in all seven supported website locales. The in-app privacy page displays the localized policy and provides the UMP privacy-options entry point when UMP reports it is required. A repository search found no direct `AdvertisingIdClient` API use in NIARIM code; the SDK may still collect automatically as documented by Google.


## Live AdMob publisher file checked

The production `https://niarim.miranima-studio.com/app-ads.txt` endpoint was fetched through Cloudflare Browser Rendering without authentication. It returned HTTP 200 and `text/plain` with the exact line `google.com, pub-4380578821900659, DIRECT, f08c47fec0942fa0`, matching the NIARIM-owned publisher ID in the release build. This confirms the public file and its content; it does not prove AdMob account-side app approval or that ads are already eligible for all inventory.


## Production privacy policy checked in all locales

Cloudflare Browser Rendering fetched the production privacy policy at /privacy/ (Japanese default) and ?lang=en, ?lang=zh, ?lang=zh-Hant, ?lang=ko, ?lang=fr, ?lang=es. All seven requests returned HTTP 200. Each rendered the localized AdMob / Advertising ID and diagnostics disclosure; the repository's legal dictionary also carries the full Mobile Ads SDK data categories in all seven locales. This is a live public-page check, not a network-traffic audit or a completed Play Console Data safety declaration.


## Current-head signed AAB verified with bundletool (2026-12-08)

A fresh release build was run after the later app-source commits so this candidate includes the latest audited app code. GitHub Actions run 48057495951, commit 8b80e766213cc942177c789e9394f3b65ec6d43f, completed successfully. Release APK build and signature verification passed; AAB build passed; the release merged-manifest guard passed; AAB upload-key signature verification passed; the new pinned bundletool validation and AAB-embedded manifest checks passed; APK, AAB, validation report and R8 reports uploaded successfully.

Downloaded the AAB artifact (niarim-release-aab, artifact ID 16165559287) and independently verified its embedded checksum. AAB size: 190,369,203 bytes. SHA-256: ddb845ee68c4613fd6d1d7b8b0e3a883ddd1bb3b4b2a6e0d5482ddb7b0198aaf. jarsigner -verify succeeded locally. Certificate owner is NIARIM Upload Key; SHA-256 fingerprint remains 11:D9:06:3D:97:47:C1:C2:67:E8:F7:AB:7D:C4:BB:67:1C:75:53:B5:3E:8B:28:E5:06:BB:E9:77:BC:56:E9:C5 and matches the configured upload key checked by CI.

The AAB's own embedded manifest (dumped by bundletool, not just Gradle's intermediate manifest) confirms package com.niarim.niarim, versionName 1.0.0, versionCode 6, minSdk 24 and targetSdk 36. The same manifest guard passed against this embedded manifest: AD_ID / AdServices declarations are present; FCM auto-init and Firebase Analytics collection are false; no coarse/fine location permissions or BROWSABLE web links; backup/cleartext protections and the eight-component exported allowlist pass. Bundletool validate exited 0. Local ZIP inspection found no .gguf voice profile, keystore, google-services.json or test-ad-unit string in the AAB.

The AAB artifact is short-retention and expires 2026-12-09 12:25:42 UTC. This is the current signed upload-key candidate, not a Play Console upload, Play App Signing certificate, Play pre-launch report, or Google approval.

## Full Flutter suite status

The full 8-shard Flutter readiness run 48056343539 was triggered by the latest app-source changes. flutter analyze completed successfully; four test shards were running and four queued at the last check. No full-suite pass/fail conclusion is claimed until all shards finish.


## Correction: previously verified AAB is no longer current-head

Run 48057495951 and its artifact remain independently verified as upload-key signed and bundletool-valid, but its source commit `8b80e766213cc942177c789e9394f3b65ec6d43f` predates the current `dev_branch` head `7569018b64107d23ed9c013b567a47816afe6c9a` by 16 commits. Those commits include app-source/localization changes, so the previous AAB must not be treated as the final latest-source submission candidate. The first full-suite attempt (48056343539) exposed two test failures: the child-safety link hardcoded locale labels (already replaced in the later branch source with localized ARB text) and a stale assertion expecting a detail-player swipe-to-mini listener that the current design intentionally removed to preserve page scrolling. The latter test expectation was aligned in commit `f971c140ab7916f4be7bb5c2a1729851d8299af1`. The updated full readiness run 48061370199 is pending behind the earlier long-running run; its result is not yet available. Rebuild and independently validate a fresh signed AAB only after the latest full suite passes.


## Regression follow-up correction

The original failed readiness shard (run 48056343539, source commit 79b72c2081d4ccbdac12f526bb7f6d5015e3830f) ran before later fixes landed. The child-safety link's hardcoded locale labels were moved to the seven-locale ARB in source commit 3c7334cab2. The blocked-author detail behavior was subsequently updated in source commit 220343b322: while blocked, the detail player is read-only and has no mini-player listener; after unblocking, the normal swipe-to-mini listener is restored. A temporary test edit expecting the listener to remain absent after unblocking was incorrect and failed focused workflow 48061370181. It has been corrected in commit `e2d92a050bb77a6067536ca96e2bd3ed1c3b685d` to expect the restored listener. The full readiness run at the corrected HEAD is still required before treating the suite as green.
