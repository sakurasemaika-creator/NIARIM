# NIARIM Google Play submission readiness

Last repository review: 2026-12-07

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
- [x] Irodori-TTS is optional at release time: when the developer-owned fixed voice profile is absent, the timeline read-aloud path uses Android system TTS; a supplied profile is validated as GGUF before packaging. The personal voice profile is not required or committed.

## Automated scan status and finding triage

The 2026-12-07 CI artifact was inspected: both pinned scanner processes completed; the report contains 0 Critical, 6 High and 3 Medium app-store-compliance findings, plus one INFO-only playcheck finding. Five High findings are source-level false positives; the genuine Data safety confirmation remains a Play Console task. NIARIM-specific release basics passed 27/27 in run 47783983121 (2026-12-07 08:50 UTC). The six additional checks verify source-level explanations for the heuristic findings. Follow-up source checks now validate the font catalogue, subscription cancellation path, auth-token storage boundary, exported intent filters, notification permission flow and observer-only accessibility finding. See [the full scan triage](google-play-scan-triage.md) and [the Data safety inventory worksheet](google-play-data-safety-inventory.md).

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

The owner can still create and export the fixed profile from a debug build through Settings → **Irodori音声設定（開発者用）**. The exported `niarim_fixed_voice.voice.gguf` is personal data, is gitignored, and must never be committed to the public repository. If the owner later chooses a private distribution mechanism, a release build can package that profile intentionally.

A previous release-build attempt against the older fail-closed Gradle configuration stopped because the private profile was absent. That result does not describe the newer optional-profile configuration; the new upload-key-signed release/AAB workflow must pass before the bundle is considered ready.

## Tests required on a Play test track

- [ ] Sign in and sign out with a clean test account. Confirm optional sign-in is explained and reviewers can reach sign-in-only features.
- [ ] Buy each Premium subscription using a Play license tester. Confirm entitlement appears only after server verification.
- [ ] Restore purchases after reinstall and account switch. Confirm expired, refunded, revoked, and cancelled subscriptions do not grant access beyond their verified entitlement.
- [ ] Cancel a subscription and confirm renewal stops while access continues only through the paid period.
- [ ] Complete account deletion from Settings and from the external URL. Verify posts, follows, bookmarks, reposts, opals, and notification tokens are erased as described, while only documented short-lived anti-abuse/completion records remain.
- [ ] Exercise the consent form and privacy-options entry point in a region/account where UMP requires them. Confirm ads are not requested before `canRequestAds()` permits them.
- [ ] Verify notifications, ads, YouTube upload/playback, font downloads, and support flows on release builds, not only debug builds.
- [ ] Inspect the Play pre-launch report and test a release-signed build on supported Android phones and tablets.

## Account-specific testing requirement

For a **personal developer account created after 2023-11-13**, Google Play requires a closed test with at least 12 testers opted in continuously for the 14 days immediately before applying for production access. This is conditional on account type and creation date; verify those details in Play Console.

## Official policy references

- Target API level: https://support.google.com/googleplay/android-developer/answer/11926878
- Testing for new personal developer accounts: https://support.google.com/googleplay/android-developer/answer/14151465
- User Data / privacy and account deletion: https://support.google.com/googleplay/android-developer/topic/9858052
- Data safety section: https://support.google.com/googleplay/android-developer/answer/10787469

## Live verification still required

The source repository confirms that the privacy and account-deletion pages are implemented and that Cloudflare has a configured worker/domain deployment. The live external pages have not yet been verified through a real public HTTP session in this workstream. Before submission, open both URLs in a clean browser session and test the Google sign-in, challenge cookie, request submission, status polling, and final completion screen.

## Scope and sign-off

The repository scanners and NIARIM-specific static checks can verify source declarations and known integration points. They cannot read Play Console forms, verify actual production network traffic, complete purchases with a live Play test account, or prove end-to-end deletion on a live account. Do not mark the release ready until the Play Console declarations and test-track items above are verified against the release candidate.


## Updated source-level review (2026-12-07)

The latest inspected scanner artifact is from run 47784206864 on commit 9132e9028228b8b85b710fdd962255964113431a. Both pinned scanners completed, NIARIM-specific checks passed 27/27, and the scanner read the manual review record as 0/7 attested. This is intentionally not marked release-ready because Play Console and real-device checks remain.

The exact false-positive reasoning and the Play Console / device-only items are recorded in [google-play-scan-triage.md](google-play-scan-triage.md). Do not interpret a successful static check as attestation of a live Play Console form, live billing transaction, public deletion endpoint, or physical-device behavior.


## Review attestation record

The repository now includes .app-review-readiness.json using the pinned scanner's documented schema. Its seven account/build-dependent checks remain marked todo, not falsely attested: demo account, live backend, reviewer notes, screenshots from the exact release build, real-device account deletion, live Data safety/runtime agreement, and reviewer-reachable IAP. The scan workflow copies this file into the scanner's isolated app root so future reports preserve these open items. The enforce flag remains false until those checks are genuinely completed.

## Repository-only compliance work status (2026-12-07)

Repository-side Google Play preflight work is complete for the currently inspected source tree: the NIARIM-specific release-basics validator passed 27/27 in the successful Google Play compliance workflow on `dev_branch` (run 47784476260). The source-level scanner triage and six targeted guard checks are maintained in `docs/google-play-scan-triage.md` and `scripts/verify_google_play_release_basics.py`.

This status is deliberately limited to source, automated checks, and repository documentation. It does not convert account-specific Play Console declarations or live release observations into code-complete claims. When repository code or SDK dependencies change, rerun the workflow and update the evidence against the new commit.