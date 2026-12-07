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

The 2026-12-07 CI preflight passed all 18 NIARIM-specific checks, and both pinned scanner processes completed. The scan emitted zero critical findings. Several High/Medium findings were traced to false-positive text matches; the remaining Play Console Data safety form and account-specific tester requirement are tracked separately. See [the full scan triage](google-play-scan-triage.md) and [the Data safety inventory worksheet](google-play-data-safety-inventory.md).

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

- [ ] In Google Play Console, confirm the developer identity is verified and the package `com.niarim.niarim` is registered to the correct developer account. Google says Play developers should check package registration status and register any apps not already registered. The global Android developer-verification rollout begins in January 2027; the initial regional rollout is already active in Brazil, Indonesia, Singapore, and Thailand.
- [ ] If NIARIM is also distributed outside Google Play, check whether its package and signing key require separate registration for those distribution channels.

Official guidance: https://developer.android.com/blog/posts/android-developer-verification-2027

## Release AAB build prerequisite: private Irodori voice profile

The release Gradle build intentionally fails closed unless the developer-owned fixed voice profile is included as a valid GGUF asset at `android/app/src/main/assets/tts/niarim_fixed_voice.voice.gguf`. This file is deliberately excluded by `.gitignore` because it contains the app owner's voice profile and must not be committed to the public repository.

To prepare it:
1. In a **debug build** on the owner's device, open Settings → **Irodori音声設定（開発者用）**.
2. Select the owner's own clean WAV reference recordings (1–32 files, up to 120 seconds total), create the fixed profile, and use **Export** to save `niarim_fixed_voice.voice.gguf`.
3. Keep that file private. Do not add it to Git or upload it to a public GitHub Release.
4. The repository helper command is `dart run tool/prepare_irodori_release_profile.dart <profile.gguf>`; it validates the GGUF header, copies to the ignored Android asset path, checks the size and prints a SHA-256 digest. A CI build needs a separately configured private delivery mechanism before it can receive this ignored file.

**Current verification:** the release workflow successfully restored the upload signing key, downloaded dependencies, passed `flutter analyze`, and verified the production API/OAuth/AdMob configuration. The release APK step then stopped because this private profile was not present on the CI runner. Consequently, no release APK or Play AAB was produced or signature-verified.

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
