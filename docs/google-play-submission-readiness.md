# NIARIM Google Play submission readiness

Last repository review: 2026-12-09 (latest source-head check `07231e3`)

This checklist separates source-code evidence from actions that must be completed in Google Play Console or on a real Android device. A successful static scan is not a Google Play approval guarantee.

## Repository evidence

- [x] Android application ID is `com.niarim.niarim`.
- [x] Compile SDK has an API 36 minimum; target SDK is explicitly floored at API 36.
- [x] The canonical HTTPS privacy-policy URL is declared in Android app metadata.
- [x] The complete privacy policy is rendered in-app and the in-app policy page also links to the public website version.
- [x] Settings exposes an account-deletion entry point to the public deletion page.
- [x] AdMob is integrated and the UMP consent flow gates AdMob initialization and ad requests.
- [x] Google Play Billing is used for digital Premium purchases and the backend verifies purchases with Google Play.
- [x] An account-deletion API route exists; the external deletion flow verifies Google identity and enqueues server-side erasure.
- [x] Irodori-TTS voice profiles are created/imported locally per device; standard Play releases do not include a developer-owned or user-owned voice profile. Android system TTS remains the fallback until a local Irodori profile is available.

## User-generated content (UGC) policy cross-check (2026-12-08)

Google Play's current [User Generated Content policy](https://support.google.com/googleplay/android-developer/answer/18265346) requires acceptance of terms before UGC upload, clear prohibitions on objectionable content and behavior, in-app reporting of content and users, user-blocking for public UGC, and reasonable ongoing moderation with action on reports. Its [moderation guidance](https://support.google.com/googleplay/android-developer/answer/12923286) also emphasizes that report and block controls must be easy to find and clearly labeled.

Repository evidence reviewed on `dev_branch`:

- [x] Terms of Use Articles 3 and 12 explicitly cover the Work Plaza. Article 3 prohibits child sexual exploitation/abuse, sexually explicit content, discrimination, hate, threats, harassment, bullying, defamation, non-consensual disclosure of personal information, excessive violence, self-harm/suicide/dangerous-act encouragement, spam, fraud, impersonation and unrelated solicitation/advertising. It also prohibits infringement of intellectual-property, portrait, privacy and other rights. Article 12 defines the reporting, blocking, moderation, hiding, suspension and appeal process.
- [x] The Article 3 and Article 12 text, including those prohibited-content categories, is present in all seven app locales: Japanese, English, Spanish, French, Korean, Simplified Chinese and Traditional Chinese.
- [x] The versioned Terms / Privacy Policy gate is `2026-12-08`. The community-post flow calls `ensureLegalConsent` before the Google-account / YouTube posting path; the gate returns false when the user declines or the agreement cannot be saved.
- [x] The Work Detail screen has a separately labeled **Report** action for a work and **Block author** action. The author's works/profile screen has separately labeled **Report user** and **Block author** menu actions. A blocked-user management screen allows unblocking.
- [x] `POST /reports` requires authentication and accepts one explicit target (a currently published work or another existing account), rejects self-reporting, validates a non-empty reason, and applies per-account report rate limits.
- [x] Blocking is persisted on both accounts, hides each account's posts from the other while signed in, and ends follows in both directions. Unblocking does not silently restore those follows.
- [x] Moderation is more than a report queue: three distinct open reporters can temporarily hide a work; moderators can dismiss, hide or unhide reports; a moderator hide records one strike per work; three strikes suspend further Work Plaza posting by default. The terms identify the contact form and support email as the appeal route.
- [x] Creator-mission qualification explicitly excludes works with `moderationHidden`, so a work hidden by moderation does not count toward creator mission rewards.

**Release-time checks still required:** verify on the final signed Android build that the work-report, user-report, block and unblock controls are visible and understandable to a reviewer; provide a working reviewer account; and ensure the support inbox / moderation admin page is actively monitored so reports are handled promptly. Complete the Content Rating and Target Audience declarations from the actual app experience. If children are included in the target audience, separately verify every applicable Families / social-feature requirement in Play Console. Sexually explicit UGC is prohibited by the current terms; do not allow it as incidental content without first implementing the additional default-on content filtering and age-screening safeguards required by Play policy.

## Automated scan status and finding triage

The latest inspected static preflight is GitHub Actions run [48038137504](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48038137504) on commit `25c78f8c74c02c1e668466172a9c8f577712dfb8`. Both pinned scanners exited successfully: app-store-compliance v2.5.7 reported 0 Critical, 6 High and 3 Medium findings; five High findings are source-level false positives and the Data safety declaration remains a genuine Play Console reconciliation task. playcheck v0.1.0 reported 0 Critical, 0 Warning and one INFO-only finding (MC001, the exported launcher `MainActivity`). NIARIM-specific release basics passed 27/27. `.app-review-readiness.json` remains at 0/7 manual attestations. The same run successfully resolved the Android `releaseRuntimeClasspath`; exact native versions are recorded in [the Data safety inventory worksheet](google-play-data-safety-inventory.md). This is static/dependency evidence, not release approval or a built-AAB audit. See [the full scan triage](google-play-scan-triage.md).

## Automated test evidence

- [x] Account-deletion transaction tests passed against a disposable DynamoDB Local table.
- [x] Account-deletion HTTP end-to-end tests passed, including the request/status path and deletion of linked records. GitHub Actions run: https://github.com/sakurasemaika-creator/NIARIM/actions/runs/47770624768
- [x] The test workflow, HTTP E2E test, account-deletion API route and erasure worker are unchanged between that successful run and the current source tree.
- [x] Flutter strict static analysis and the targeted subscription/reward tests passed on commit `dcb40e2ca38b5759015ff3a7fe1deadd1cd636ec`.
- [x] Both Google Play static scanners completed on that commit; NIARIM-specific release basics passed 18/18.

These automated tests use local services and do not establish that the production website, deployed AWS resources, or live Google Play Billing catalogue behave identically. Release-device and Play test-track checks below remain required.

## Values to enter or confirm in Play Console

| Play Console field | Value / action |
|---|---|
| Privacy policy URL | `https://niarim.miranima-studio.com/privacy/` |
| Account deletion URL | `https://niarim.miranima-studio.com/account-deletion/` |
| Contains ads | **Yes** — NIARIM integrates Google AdMob. |
| App access | Provide reviewer instructions and a working test account for any sign-in-only feature that reviewers need to inspect. Never place the owner's real credentials in public materials. |

The reviewer walkthrough is drafted in [google-play-reviewer-notes-template.md](google-play-reviewer-notes-template.md). The dedicated account, credentials, OAuth reachability and release-candidate steps remain open until verified.
| Data safety | Complete it from the actual SDK and backend data inventory. Review AdMob, Google Sign-In, Firebase Cloud Messaging, YouTube API and NIARIM server flows. Do not copy answers from this checklist or infer the form solely from the privacy policy. |
| Data deletion section | **Yes, a request mechanism exists.** Complete the Play Console deletion questions and enter the external account-deletion URL above. Disclose the actual deletion process and any narrow retention exceptions; do not describe a queued request as instant deletion. |
| Content rating | Complete the current questionnaire using the app's actual drawing, animation, and user-generated-content/community features. |
| Target audience | Select the actual intended age groups and satisfy any child/family policies triggered by that choice. The privacy-policy wording alone does not determine this field. |
| Subscriptions | Verify product IDs, base plans, regional prices, billing periods, grace/account-hold settings, and disclosures against the live Play Console catalogue. |
| Store listing | Confirm app name, descriptions, icon, phone/tablet screenshots, feature graphic (if required), support contact, and each localized listing. |
| Release | Upload a signed Android App Bundle (.aab), verify Play App Signing, and inspect the pre-launch report before production rollout. |

## Android developer verification (2027 rollout)

- [ ] In Google Play Console, confirm the developer identity is verified and the package `com.niarim.niarim` is registered to the correct developer account. Google says Play developers should check package registration status and register any apps not already registered. The Android developer-verification rollout began regionally on 30 September 2026 and expands globally during 2027. Google Play says it automatically registers eligible apps for most verified Play developers, but any remaining unregistered package/signing-key pairs must be checked and registered. Google’s distributor guidance gives 1 March 2027 as the target readiness date.
- [ ] If NIARIM is also distributed outside Google Play, check whether its package and signing key require separate registration for those distribution channels.

Official guidance: https://developer.android.com/blog/posts/android-developer-verification-2027 and https://developer.android.com/developer-verification/guides/distributor-resources

## Irodori TTS in the public release

Irodori is an optional on-device TTS enhancement. The public release does **not** bundle the developer's private cloned voice profile. Without that profile (or on unsupported ABIs / devices below the runtime memory threshold), the app falls back to Android system TTS. This avoids distributing the owner's voice data inside a public APK/AAB.

The Gradle release check accepts the profile as optional, but validates the file if it is deliberately supplied: it must be a non-empty GGUF file. The CI smoke workflow creates a temporary valid-header fixture only to verify the packaging path and removes it before the job ends; it is not a real voice model and is never uploaded or retained.

Irodori voice creation is now a user-facing, device-local feature in Settings. Each user can record with the microphone or import supported WAV references, create a local profile, and export/import it as a `.niavoice` file. Reference audio, profiles and share files are not sent to NIARIM servers or databases. Public APK/AAB builds must not bundle a user's personal voice profile or source recordings; each device creates or imports its own profile.

**Current signed AAB evidence (build 7; technical verification passed, manual release gates remain open).** GitHub Actions run [48185380129](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48185380129), on 2026-12-08 and source commit `686c30347645a11df6dac21cc145deb8afac30a5` (the `dev_branch` HEAD at verification), completed successfully. Flutter static analysis reported no issues; the release APK and AAB build steps passed; APK signature verification, AAB `jarsigner -verify`, upload-key certificate SHA-256 comparison, bundletool validation, and merged-release-manifest privacy/exported-component checks all passed. The downloaded AAB artifact was independently checked: ZIP integrity passed, its included SHA-256 file matched the AAB bytes (`7f648620fae35796722b3d323f1bedecb96dbb8810f41ba1bc7836e03f2b816c`), and `jarsigner` returned `jar verified`. The signer is `NIARIM Upload Key`; its SHA-256 is `11:D9:06:3D:97:47:C1:C2:67:E8:F7:AB:7D:C4:BB:67:1C:75:53:B5:3E:8B:28:E5:06:BB:E9:77:BC:56:E9:C5`, matching the CI comparison step. Bundle manifest: package `com.niarim.niarim`, version `1.0.0 (7)`, minSdk 24, targetSdk 36. AAB artifact: [run 48185380129](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48185380129), artifact `niarim-release-aab` (expires 2026-12-09 23:37:37 UTC). **This establishes a technically valid signed upload bundle, not full Play Console submission readiness or Play approval.** Do not mark the manual attestations complete: the dedicated reviewer account, release-device checks, Data safety answers, store listing, content rating/target audience, account-deletion test, IAP restore/reviewer reachability and other Play Console declarations remain open.

## Tests required on a Play test track

- [ ] Sign in and sign out with a clean test account. Confirm optional sign-in is explained and reviewers can reach sign-in-only features.
- [x] License-tester billing tests completed on 2026-12-05: monthly purchase and grant, cancellation and expiry, yearly purchase and grant, developer refund and revocation, with server-side purchase verification on in production.
- [ ] Restore purchases after reinstall and account switch on the release candidate. Confirm expired, refunded, revoked, and cancelled subscriptions do not grant access beyond their verified entitlement.
- [ ] On the release candidate, buy with the sign-in prompt shown when signed out, and cancel from inside the app; confirm renewal stops while access continues only through the paid period.
- [ ] Complete account deletion from Settings and from the external URL. Verify posts, follows, bookmarks, reposts, opals, and notification tokens are erased as described, while only documented short-lived anti-abuse/completion records remain.
- [ ] Exercise the consent form and privacy-options entry point in a region/account where UMP requires them. Confirm ads are not requested before `canRequestAds()` permits them.
- [ ] Verify notifications, ads, YouTube upload/playback, font downloads, and support flows on release builds, not only debug builds.
- [ ] Inspect the Play pre-launch report and test a release-signed build on supported Android phones and tablets.

## Account-specific testing requirement

For a **personal developer account created after 2023-11-13**, Google Play requires a closed test with at least 12 testers opted in continuously for the 14 days immediately before applying for production access. NIARIM's Play Console account is an organization account (MIRANIMA), so this requirement does not apply; confirm the account-type display in Play Console once before submission.

## Submission-time state checks (2026-12-08)

- [ ] Year-end campaign flag must be OFF during review so the reviewer sees the normal purchase flow (premium pages and purchase button visible). It is switched ON only after approval. Verify the flag state immediately before submitting.
- [ ] YouTube OAuth verification (`youtube.force-ssl`) is still pending: until verified, the 100-user cap applies and API uploads can be locked private, so a reviewer testing posting may see a failure or a private video. Cover this in the reviewer notes and complete the demo-video submission.
- [x] Source-level legal-consent gate version is `2026-12-08` (`kLegalDocumentsVersion`); devices with an older stored version are prompted again before sign-in, Work Plaza posting, or Premium purchase. A regression test covers the new-version prompt.
- [ ] On the release candidate, verify the exact current Terms / Privacy Policy text is displayed, both policy links open, declining blocks the protected action, and agreeing records the current version.

## Official policy references

- Target API level: https://support.google.com/googleplay/android-developer/answer/11926878
- Testing for new personal developer accounts: https://support.google.com/googleplay/android-developer/answer/14151465
- User Data / privacy and account deletion: https://support.google.com/googleplay/android-developer/topic/9858052
- Data safety section: https://support.google.com/googleplay/android-developer/answer/10787469

## Live verification still required

The public privacy page is live with the current wording (repository evidence records `/privacy/` and `/terms/` returning 200 on 2026-12-08). Cloudflare Browser Rendering confirmed the production `/account-deletion/` page loads without login and contains the Google sign-in container, confirmation form, retry control, and privacy link; this did not submit a deletion request. What remains unverified is the full production deletion flow: on a clean browser session with a disposable account, test Google sign-in, request submission, status polling, the final completion screen, and server-side erasure.

## Scope and sign-off

The repository scanners and NIARIM-specific static checks can verify source declarations and known integration points. They cannot read Play Console forms, verify actual production network traffic, complete purchases with a live Play test account, or prove end-to-end deletion on a live account. Do not mark the release ready until the Play Console declarations and test-track items above are verified against the release candidate.


## Updated source-level review (2026-12-08)

The latest inspected scanner artifact is from run 48008140682 on commit `c2965d05391aaf38a64b150302d753be1d502000`. Both pinned scanners completed: app-store-compliance reported 0 Critical, 6 High and 3 Medium; playcheck reported 0 Critical, 0 Warning and one INFO-only MC001 finding for the exported launcher activity. NIARIM-specific checks passed 27/27, and the scanner read the manual review record as 0/7 attested (checked 2026-12-08). The source-level gate for legal consent is now version `2026-12-08`; release-device confirmation remains open. This is intentionally not marked release-ready because Play Console and real-device checks remain.

The exact false-positive reasoning and the Play Console / device-only items are recorded in [google-play-scan-triage.md](google-play-scan-triage.md). Do not interpret a successful static check as attestation of a live Play Console form, live billing transaction, public deletion endpoint, or physical-device behavior.


## Review attestation record

The repository now includes .app-review-readiness.json using the pinned scanner's documented schema. Its seven account/build-dependent checks remain marked todo, not falsely attested: demo account, live backend, reviewer notes, screenshots from the exact release build, real-device account deletion, live Data safety/runtime agreement, and reviewer-reachable IAP. The scan workflow copies this file into the scanner's isolated app root so future reports preserve these open items. The enforce flag remains false until those checks are genuinely completed.

## Repository-only compliance work status (2026-12-08)

Repository-side Google Play preflight documentation reflects the 2026-12-08 login-session boundary, exported-only posting, organization-account testing rule, completed license-tester billing tests, and the current legal-consent gate version. The latest inspected release-basics validator passed 27/27 on commit `c2965d05` (run 48008140682). The source-level scanner triage and targeted guard checks are maintained in `docs/google-play-scan-triage.md` and `scripts/verify_google_play_release_basics.py`.

This status is deliberately limited to source, automated checks, and repository documentation. It does not convert account-specific Play Console declarations or live release observations into code-complete claims. When repository code or SDK dependencies change, rerun the workflow and update the evidence against the new commit.

## Child Safety Standards preparation (2026-12-08)

Google's current Child Safety Standards guidance lists externally published CSAE standards, an in-app feedback mechanism, appropriate CSAM action, compliance with applicable child-safety law, and a designated point of contact. The policy applies to Social and Dating category apps, as well as the specified anonymous/random chat apps. NIARIM's primary product is an animation-creation app with a public UGC community; verify the actual Play Console category rather than assuming either applicability or exemption.

- [x] The app's Terms of Use Article 3 prohibits child sexual exploitation/abuse content and sexual depictions or solicitation of children in all seven app locales.
- [x] The app has in-app work reporting and user reporting; authenticated users can block creators and manage blocked users.
- [x] Existing moderation provides an admin queue, temporary work hiding, account posting suspension, and a `child_safety` triage category.
- [x] A report reason that begins with the explicit `[CSAE]` marker is stored as `category: child_safety`; the admin card displays a dedicated priority label.
- [x] Child-safety emails use a separate priority lane, so ordinary report-mail traffic cannot consume the 30/day ordinary budget. The safety lane is limited to one email per target per hour and 100/day (JST), with one daily overflow alert.
- [x] A seven-language public standards page has been added to `NIARIM-web/dev_branch`: https://niarim.miranima-studio.com/child-safety/
- [x] The in-app work/user report dialog links directly to the public standards page using the app's selected language; release-device reachability remains a manual check.
- [x] A repository-side incident response runbook has been added at `docs/google-play-child-safety-runbook.md`.
- [x] The public Child Safety Standards page is deployed and returned rendered HTML to unauthenticated browser requests in all seven languages on 2026-12-08. The title, localized page text, reporting instructions, contact mailbox, and Terms / Privacy links were verified in each language. The default English route returned navigation status 200. Cloudflare reports Worker version `2714` at 100% traffic (deployment `d69b423c-d556-4166-b892-92d1a4440b39`, `2026-12-08T07:54:22Z`).
- [ ] Confirm direct reachability from a second independent geographic region; the seven-language checks used Cloudflare Browser Rendering from one execution region.
- [ ] Confirm the app category and complete the Child Safety Standards declaration if the category or feature scope triggers it.
- [ ] Designate a **specific individual** who can discuss CSAM prevention/enforcement and take action; enter that person's name and contact information in Play Console. The public support mailbox (`support@miranima-studio.com`) is not, by itself, the individual designation.
- [ ] Establish and test the monitoring/backup rota for the child-safety inbox and moderation queue. Do not claim 24/7 monitoring or an SLA until it actually exists.
- [ ] On the release candidate, verify in-app report/block controls, access to the public standards page, and the moderation actions with a test account.

Important implementation limitation: the ordinary work auto-hide rule still waits for reports from three distinct accounts. A `[CSAE]` report receives a separate priority email and admin label, but does not itself auto-hide the work; the runbook requires a moderator to prioritize a credible report and hide the relevant Work Plaza listing manually without waiting for that threshold. The priority email is asynchronous and capped; it is not 24/7 monitoring, automatic detection, a response-time guarantee, or a substitute for a named human point of contact.

This section is source/repository preparation only. It is not a Play Console self-certification and does not attest that the public deployment, named point of contact, or release-device checks are complete.

## AI-only follow-up record (2026-12-08)

The post-review CI investigation, recursive submodule checkout correction, current workflow run state, and remaining AI-completable vs. human-only tasks are tracked in [google-play-ai-only-followup-2026-12-08.md](google-play-ai-only-followup-2026-12-08.md). The follow-up is intentionally not a release sign-off; its CI build and fresh compliance scan must be observed to completion.


## Resolved Android runtime SDK inventory (2026-12-08)

CI run [48038137504](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48038137504) completed both the static scan and Android release runtime dependency resolution. The resolved versions include Google Mobile Ads 24.9.0, Firebase Messaging 25.1.3, Firebase Installations 19.1.2, Google Play Billing 8.0.0 and Google Sign-In's Play Services Auth 21.6.0. No Firebase Analytics, Crashlytics or Performance artifact appeared in the resolved graph. See the Data Safety worksheet for the full graph and interpretation.

This is not yet an AAB inspection. The merged release manifest and final signed AAB from the final source commit still need to be inspected before the Data Safety declaration is finalized. The current signed AAB evidence is from an older commit and must not be submitted.


## Merged Android release manifest evidence (2026-12-08)

CI run [48039276384](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48039276384) successfully resolved the release runtime dependencies and generated the merged release manifest without signing. The manifest targets API 36 (min API 24), includes the AdMob Advertising ID permission and Android AdServices ID / attribution / topics permissions, sets FCM auto-init default to false, disables Firebase Analytics collection, declares no coarse/fine location permission, and has backup and cleartext traffic disabled. MainActivity is exported for launcher and the intended .niashare import filters; it has no browsable web deep-link filter. See google-play-data-safety-inventory.md for the full permission and component audit.

Data Safety implication: do not attest that Advertising ID is disabled. The Mobile Ads SDK's current Data Safety disclosure must be reconciled with the actual Play Console form. This is still not a signed AAB inspection, runtime network audit, Play Console attestation or release approval.


## Latest CI and merged-manifest guard (2026-12-08)

The latest completed preflight is [run 48041550979](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48041550979), commit 7862bf4b6ccd857aea00fa6fa7e75c1930f86157. app-store-compliance reported 0 Critical / 6 High / 3 Medium; playcheck reported 0 Critical / 0 Warning / one INFO-only MC001 for the exported launcher; NIARIM release basics passed 27/27. The corrected merged-manifest guard passed, confirming API 36 target, intentional AdMob AD_ID permissions, FCM auto-init off, Firebase Analytics collection off, no coarse/fine location permission or BROWSABLE deep-link, backup/cleartext protections, and the reviewed eight-component exported allowlist. Manual attestations remain 0/7.

The release build workflow now runs the same guard against the release build's merged manifest and verifies the persistent upload-key signature on both APK and AAB. Run [48041551137](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48041551137) is the current signed release build; its final AAB signature and artifact upload remain pending at the time of this documentation update. This does not mark Play submission ready.


## Signed AAB and Advertising ID clarification (2026-12-08)

The release build [run 48041551137](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48041551137) completed successfully. APK and AAB builds succeeded, the merged-manifest privacy guard passed, APK signature verification passed, and AAB `jarsigner` verification plus upload-key certificate fingerprint comparison passed. The AAB artifact is `niarim-release-aab` (artifact ID 16159067788; short retention). Downloaded AAB SHA-256: `779c8efe5bc9791ddaf5dfacc483ae7e457b437370bccdf037971bd47f10af25`. This is a signed upload-key candidate, not a Play-upload/submission approval.

Advertising ID is optional under Google's official Android Mobile Ads SDK disclosure. Current merged manifest includes AD_ID and Android AdServices ID/Attribution/Topics permissions; this is the current standard AdMob configuration, not a Play mandate to collect the ID. NIARIM's UMP gate is present, but `canRequestAds()` is not itself a global opt-out of Advertising ID collection. Keep the corresponding Device or other IDs / advertising-purpose disclosure if this default remains. Removing AD_ID is a valid privacy/product option, but requires a deliberate code/manifest change, checking the AdServices permissions and actual ad behavior, rebuilding and verifying the AAB, and updating Data safety. No such change was made automatically.

Latest follow-up preflight [run 48042182379](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48042182379): 0 Critical / 6 High / 3 Medium; Playcheck 0 Critical / 0 Warning / 1 INFO-only; release basics 27/27; manual attestations 0/7. Remaining High Data Safety finding is a Console declaration reconciliation, not proof that AD_ID is mandatory.


## Final artifact profile and AdMob policy cross-check (2026-12-08)

The signed AAB from run 48041551137 was downloaded and checked locally. Its embedded SHA-256 file matches the 190,366,544-byte AAB. The archive contains 864 entries; `BUNDLE-METADATA` is 61.62 MiB compressed (R8 mapping and native debug symbols, not installed payload). The sum of compressed base-module entries plus one ABI's native libraries is approximately 53.32 MiB (arm64-v8a), 62.54 MiB (armeabi-v7a), or 52.14 MiB (x86_64), before Google Play's own optimized APK generation. This is a rough archive estimate only; the exact device download size must be read from Play Console or bundletool. Google's current base-module compressed download ceiling is 500 MB.

The public privacy policy's AdMob disclosure (Advertising ID / App Set ID, IP address, app interactions, diagnostics, sharing and TLS) is present in all seven supported website locales; the in-app privacy screen displays the localized policy and conditionally exposes the UMP privacy-options form when required. No direct `AdvertisingIdClient` call was found in NIARIM source; the Mobile Ads SDK may nevertheless collect identifiers automatically. The presence of `AD_ID` is not a Play requirement to collect it; collection is optional. Current release configuration retains the permission, so use the current SDK disclosure for the conservative Data safety declaration unless the product owner chooses an opt-out build.

This section supersedes earlier paragraphs above that said the current signed AAB was still pending. The AAB has now been built, downloaded, checksum-verified and confirmed by CI to use the configured upload key. It has not yet been uploaded to Play Console or accepted by Google Play.


## Live AdMob app-ads.txt verification (2026-12-08)

Cloudflare Browser Rendering fetched `https://niarim.miranima-studio.com/app-ads.txt` unauthenticated from the production domain. Origin response status was HTTP 200, content type `text/plain`, and the response body exactly contained `google.com, pub-4380578821900659, DIRECT, f08c47fec0942fa0`. This matches the NIARIM-owned AdMob publisher ID configured in the release build. The repository source `NIARIM-web/public/app-ads.txt` contains the same line. This verifies public file delivery and publisher ID text, not the separate AdMob account-side app approval / inventory status.


## Live privacy-policy AdMob disclosure check (2026-12-08)

Cloudflare Browser Rendering fetched the production privacy page without authentication for all seven locale routes: /privacy/ (Japanese default), ?lang=en, ?lang=zh, ?lang=zh-Hant, ?lang=ko, ?lang=fr, and ?lang=es. Every route returned HTTP 200 and rendered the localized AdMob disclosure, including the Advertising ID reference and diagnostics disclosure. The repository's seven-locale legal dictionary also contains the full localized Mobile Ads SDK disclosure (IP address, interactions, diagnostics, device/account identifiers, sharing and TLS). This verifies the public policy routes and their localized ad disclosure; it does not establish SDK network behavior or replace the Play Console Data safety form.


The in-app privacy policy was separately checked in all seven Flutter ARB locale files. Each Article 3 includes the AdMob and Advertising ID disclosure, so the release UI's localized policy text is aligned with the public website's seven locale routes.


## Current-head AAB / bundletool verification (2026-12-08)

Supersedes the earlier AAB-pending status above. Fresh build run 48057495951 completed successfully on current app-source checkpoint 8b80e766213cc942177c789e9394f3b65ec6d43f. APK and AAB release builds passed; APK and AAB signatures passed; merged-manifest privacy guard passed; pinned bundletool 1.18.3 validate passed; bundletool's dump of the manifest embedded in the AAB was parsed and passed the same guard and exact version/package checks. The artifacts were uploaded.

Downloaded AAB (niarim-release-aab, artifact ID 16165559287) checksum-verified locally: 190,369,203 bytes, SHA-256 ddb845ee68c4613fd6d1d7b8b0e3a883ddd1bb3b4b2a6e0d5482ddb7b0198aaf. jarsigner -verify also passed locally. Certificate SHA-256 fingerprint 11:D9:06:3D:97:47:C1:C2:67:E8:F7:AB:7D:C4:BB:67:1C:75:53:B5:3E:8B:28:E5:06:BB:E9:77:BC:56:E9:C5 matches the configured upload certificate checked by CI.

The actual AAB manifest confirms application ID com.niarim.niarim, version 1.0.0 (versionCode 6), minSdk 24, targetSdk 36. The manifest guard confirms AD_ID / AdServices permissions, FCM auto-init false, Firebase Analytics collection false, no coarse/fine location permission or BROWSABLE web link, backup and cleartext protections, and eight reviewed exported components. AAB archive inspection found no private .gguf voice profile, keystore, google-services.json or test-ad-unit string.

The full Flutter readiness suite run 48056343539 has flutter analyze success; its 8 test shards are still in progress/queued, so no full-suite result is claimed yet. Manual attestations remain 0/7; the signed AAB is not yet uploaded to Play Console and no approval is implied.


## AAB freshness correction and rebuild gate (2026-12-08)

The signature and embedded-manifest verification above remains valid for artifact run 48057495951, but the phrase “current-head” is superseded: comparing its source commit `8b80e766213cc942177c789e9394f3b65ec6d43f` with the later `dev_branch` head `7569018b64107d23ed9c013b567a47816afe6c9a` shows 16 intervening commits, including app-source and localization changes. Therefore that AAB is a verified historical candidate, not a bundle of the latest source. A new full readiness run was queued after the regression-test alignment commit `f971c140ab7916f4be7bb5c2a1729851d8299af1` (run 48061370199); wait for all shards to complete, resolve any real failures, then rebuild and re-verify the signed AAB from the final tested HEAD before upload. Do not submit the older artifact as the final candidate.


## Full-suite follow-up correction (2026-12-08)

The first full readiness run 48056343539 was on older commit 79b72c2081d4ccbdac12f526bb7f6d5015e3830f. It found two failures: child-safety link hardcoded localized labels (fixed in later source commit 3c7334cab2 by using ARB localization), and a blocked-author detail assertion that no longer matched the later detail-player swipe behavior. The later source commit 220343b322 restored the swipe-to-mini affordance after unblocking while retaining read-only behavior during the block. A follow-up test edit briefly changed the expected post-unblock state to absent and failed the focused repost-ranking workflow 48061370181; this was corrected in commit e2d92a050bb77a6067536ca96e2bd3ed1c3b685d to expect the restored listener. The next full readiness run from this corrected HEAD is required; neither earlier run constitutes a full-suite pass.


## Latest-source signed AAB verification (2026-12-08)

- Build workflow: [run 48062044761](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48062044761), success on app-source HEAD `5b7dbe2ad3536a0537a0559f3e90fba6e211198d`.
- Signed AAB artifact: `niarim-release-aab` (artifact ID `16170231275`); locally extracted from the downloaded artifact wrapper to `NIARIM-1.0.0-6-release-latest.aab`.
- SHA-256: `b94831437af9b7e67e5611af3e058b691164c7b438f61c320b1651983e8579df` (matches the SHA-256 sidecar inside the artifact).
- Upload certificate SHA-256: `11:D9:06:3D:97:47:C1:C2:67:E8:F7:AB:7D:C4:BB:67:1C:75:53:B5:3E:8B:28:E5:06:BB:E9:77:BC:56:E9:C5`; owner `CN=NIARIM Upload Key, OU=Release, O=NIARIM, C=JP`.
- Workflow passed APK release build/signature verification, AAB release build, merged-manifest privacy/exported-component guard, AAB signature and upload-key fingerprint match, pinned bundletool 1.18.3 validation, and bundletool extraction/verification of the AAB's embedded base manifest.
- Embedded manifest: package `com.niarim.niarim`, version `1.0.0`, versionCode `6`, minSdk `24`, targetSdk `36`; `AD_ID` and Android AdServices permissions present by deliberate configuration; FCM auto-init and Firebase Analytics collection disabled; no coarse/fine location permission or BROWSABLE web deep link. One `base` module.
- This is upload-key-signed, not yet uploaded to Play Console and not a Play-approved release. Full eight-shard Flutter suite is still pending behind the earlier long-running readiness run; do not mark the entire test suite green until it completes.

## Source, store-listing and production URL recheck — 2026-12-09

### Latest compliance and SDK evidence

[Google Play compliance run 48199430249](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48199430249) completed both jobs successfully on dev_branch commit 7f653aea9a6b564eeaa58c8143d9ecd9f2918e8b. App-store-compliance v2.5.7: 0 Critical / 7 High / 3 Medium. Playcheck v0.1.0: 0 Critical / 0 Warning / one INFO-only MC001 for the exported launcher/file-import activity. NIARIM-specific release basics: 27/27. The Android release runtime dependency inventory and merged-manifest guard both completed successfully.

The seven High scanner matches include five reviewed source-level false positives and two related Play Console advertising disclosures (Data safety / Mobile Ads SDK and Advertising ID). The merged manifest includes AD_ID and Android AdServices ID / attribution / topics permissions. Do not state that Advertising ID is disabled or absent. The Play Console Data safety and Advertising ID declarations remain to be completed and reconciled with the SDK inventory; the 27/27 repository guard is not an approval.

### Public policy and account-deletion URLs

The latest production niarim-web Worker deployment is deployment 71854e45-2674-4748-81e0-0364fa4e1538, with version 381c62d2-75fd-4455-978b-7852da1c1164 receiving 100% traffic from 2026-12-09T00:41:26Z. Unauthenticated production Browser Rendering checks on 2026-12-09 returned HTTP 200 for:

- Privacy policy: https://niarim.miranima-studio.com/privacy/ (page title: Privacy Policy | NIARIM).
- Account deletion: https://niarim.miranima-studio.com/account-deletion/ (page title: Delete your NIARIM account). The rendered page lists data deleted, limited retained records and their stated expiry/retention rationale, and exposes Google identity verification plus the delete-account initiation flow.
- Child Safety Standards: https://niarim.miranima-studio.com/child-safety/ (page title: Child Safety Standards | NIARIM); the live page includes the CSAE prohibition and support contact.

These checks verify unauthenticated page delivery and visible content. They do not prove that the authenticated deletion transaction has been exercised to completed erasure, or that a named Child Safety Point of Contact has been registered.

### Store listing source and creative inventory

The repository's Google Play metadata contains all three required text fields (title, short description, full description) for seven locales: ja-JP, en-US, es-ES, fr-FR, ko-KR, zh-CN and zh-TW. Current source lengths are within Google's published limits: maximum title 6/30, short description 57/80 and full description 2,812/4,000 characters. Google reference: https://support.google.com/googleplay/android-developer/answer/9859152.

The committed store creative inventory contains the expected file matrix in all seven locales: eight phone screenshots, eight 7-inch tablet screenshots, six 10-inch tablet screenshots, six Chromebook screenshots, one feature graphic and one promo video per locale, plus the 512×512 app icon. This confirms source-file coverage, not that screenshots were recaptured from or visually compared against the final signed AAB. The store-asset README says the seven promo videos still need to be uploaded to YouTube and their URLs entered in each language's listing; no YouTube uploads or Play Console entries were verified here.

### Play Billing product identifiers

The app and backend source use the same two subscription product IDs: niarim_premium_monthly and niarim_premium_yearly. This verifies client/server source consistency only. The live Play Console product catalogue, base plans, availability, regional pricing, test-track configuration and reviewer purchase path remain unverified. Existing license-tester purchase/cancel/expiry/refund checks are recorded above; release-candidate restore after reinstall/account switch and reviewer reachability remain open.

### Release decision after this recheck

**Still not ready to submit.** The source-side store copy, localized asset-file coverage, public legal URLs, account-deletion page and child-safety page have all been inspected. The seven manual attestations in .app-review-readiness.json remain todo. Remaining work requires the Play Console and/or signed release-device: Data safety and Advertising ID declarations; account type, app access/reviewer credentials, target audience, content rating, ads and child-safety declarations; subscription products/base plans and reviewer purchase access; final screenshot-vs-AAB confirmation and video URL registration; real account-deletion completion test; permission/UMP/IAP restore tests; Play upload, App Signing confirmation and pre-launch report.

## Release AAB freshness correction — 2026-12-09

The signed AAB 1.0.0 (7) in run 48185380129 remains technically valid for source commit `686c30347645a11df6dac21cc145deb8afac30a5`, but it is **not the current application-source candidate**. Subsequent commits changed production app code, including:

- `lib/screens/community/community_work_detail_screen.dart`: community work detail layout and action behavior.
- `lib/screens/community/widgets/community_shorts_viewer.dart`: PC portrait / beside-player detail panel, tag display, and related viewer layout.
- `lib/screens/community/widgets/community_work_description.dart`: description display/test seam.
- `lib/screens/community/widgets/community_youtube_comments_section.dart`: comment display adjustment.
- `lib/screens/rewards/login_bonus_sign_in_banner.dart`: testable sign-in banner state.
- Related tests and capture cases were updated in `test/community_detail_metadata_test.dart`, `test/community_shorts_panels_test.dart`, `test/community_work_time_date_l10n_test.dart`, `test/visual/creation_moments_capture_test.dart`, and `test/visual/plaza_tabs_capture_test.dart`.

The full eight-shard Flutter readiness run [48230830850](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48230830850) is running against app-source checkpoint `d55f60b4f2d270d6cdc0613bc00feeb09657a9e1`. The only app-source change after that checkpoint is the canonical formatter's removal of one trailing blank line from `community_shorts_viewer.dart` in commit `f49b305f7597d049a0451e8ee1e883102ad94a54`; the latest subsequent commits are documentation / CI workflow changes. The formatter check passed on `f49b305`, and the latest static analyzer passed.

**Do not submit AAB build 7 as the final release.** After every shard in the eight-part Flutter suite passes, create a new signed release APK/AAB from the then-current `dev_branch` HEAD, verify the APK/AAB signatures, upload-certificate fingerprint, bundletool structure and embedded manifest, and then compare the store screenshots and reviewer instructions against that exact build. The seven manual Play attestations remain open; this correction does not change any of them.
## Latest source-head checks and near-term account tasks — 2026-12-09

[Google Play compliance run 48232964461](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48232964461) completed successfully on branch head `07231e3406497d56741f7c55fa64b01d45bcd0a5`. The static scanner and Android release SDK / merged-manifest jobs both succeeded:

- app-store-compliance v2.5.7: 0 Critical code risks, 7 High findings, 3 Medium findings. Five High findings are the source-level false positives already triaged in docs/google-play-scan-triage.md. The two open items are the Data safety / AdMob disclosure and the Advertising ID declaration; these need actual Play Console confirmation.
- playcheck v0.1.0: 0 Critical, 0 Warning and one INFO-only MC001 for the intentionally exported MainActivity launcher / selected `.niashare` file import.
- NIARIM release basics: 27/27 passed, 0 failed.
- Release SDK inventory and merged-manifest guard completed successfully. Exact native SDKs and manifest interpretation are recorded in docs/google-play-data-safety-inventory.md.

### Store listing metadata and creative inventory

The source metadata validator's rules were re-run against the current store/aso/metadata.json: all seven locales have the required Apple and Google Play title / short / full text fields; every field is non-empty, URL-free and within its configured character limit; Apple keywords fit the 100-byte limit and contain no duplicates. Google Play text lengths are: title 6/30 in every locale; short description 23–57/80; full description 789–2,812/4,000.

The recursive asset inventory contains 212 files: 204 PNGs, 7 promo MP4s and the README. Each of the seven locales has 8 phone screenshots, 8 7-inch tablet screenshots, 6 10-inch tablet screenshots, 6 Chromebook screenshots, one feature graphic and one promo video. The 512×512 icon source is present; no PNG or MP4 exceeds 8 MB. This validates the committed source inventory and file sizes, not the pixel dimensions of every binary asset, upload to Play Console, YouTube hosting of the promo videos, or exact screen parity with the eventual current-source signed AAB.

### Two global administrative deadlines to schedule

- **Android developer verification:** Google announced that global rollout begins in January 2027 and expands gradually. In Play Console, check whether package `com.niarim.niarim` is already registered to the verified developer identity and register it if it is not. This is a rollout milestone, not a January 1 hard deadline. Google says most Play apps are registered automatically, but the developer must check the actual package status and any apps distributed outside Play. Sources: https://developer.android.com/blog/posts/android-developer-verification-2027 and https://developer.android.com/developer-verification/.
- **Trader / non-trader declaration:** all active Play developer accounts must submit the declaration by **2027-02-01**, regardless of app distribution country. The choice must reflect actual commercial activity under EEA / UK law; it is a legal self-declaration and must not be selected from assumptions about the Japan-first launch. The planned ads and in-app purchases make it important to assess the actual business activity. Complete the declaration truthfully in Play Console. Source: https://support.google.com/googleplay/android-developer/answer/17594752?hl=ja.

These account declarations are not CI checks. No Play Console connection is available to this workflow, so actual package-registration status, developer identity verification, and trader declaration remain unverified.

### Current test and AAB release gate

The signed AAB build 7 from run 48185380129 is a historical signed artifact and does not contain the later Work Plaza / PC portrait viewer / description / comments / login-bonus source changes listed in the Release AAB freshness correction above. Do not upload it as the final current release. The latest full eight-shard Flutter readiness run [48230830850](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48230830850) is still queued/running; its analyzer job succeeded and its test shards have not all completed. A formatter-only source cleanup in `community_shorts_viewer.dart` subsequently passed its dedicated format run `48232518565`. Wait for all eight readiness shards to finish successfully, then increment `versionCode` from 7 to at least 8, rerun the relevant tests, and build a new upload-key-signed AAB from the final tested source. Validate APK/AAB signature, upload-key SHA-256, bundletool, embedded manifest, SDK inventory and screenshots against that exact build. No build 8 AAB has been created in this update.

Play Console and real release-device gates remain open: Data safety / Advertising ID declaration; target audience and content rating; ads / app access / reviewer account; Child Safety Point of Contact; live product base plans and restore/reviewer purchase flow; completed real account-deletion test; promo video URLs and final screenshot parity; Play App Signing and pre-launch report. The seven `.app-review-readiness.json` attestations remain todo.