# NIARIM Android / Google Play scan finding triage

Reviewed: 2026-12-09  
Latest inspected report: GitHub Actions run 48232770922 (2026-12-09, push-triggered)  
Inspected commit: 391f9ae0bb9d789fa186482e3b9626953855aea7  
Rule pack: app-store-compliance v2.5.7 and playcheck v0.1.0

This is a source-level review of the exact findings in the uploaded CI artifact. It does not attest to Play Console declarations, production network traffic, or release-device behavior.

## High findings

| Rule | Scanner location | Result | Evidence / remaining action |
|---|---|---|---|
| BOTH-PLACEHOLDER | assets/font_catalog/font_catalog.json:95 | False positive | The match is a real Google Fonts family entry in the downloaded font catalogue, not sample copy or placeholder text. The catalogue records a official Google Fonts or Noto CJK source URL, family name, filename, licence and byte size. A new repository check validates the catalogue schema and unique IDs. |
| BOTH-SUBSCRIPTION-HARD-CANCEL | lib/widgets/secondary_click_menu.dart:111 | False positive | The matched button.onCanceled?.call() is Flutter's callback when a popup menu is dismissed. It is unrelated to subscription cancellation. PremiumScreen exposes premiumCancelSubscriptionButton, calls premium.cancelPlaySubscription(), and links to Google Play subscription management. A new repository check guards these paths. |
| GOOGLE-DATASAFETY-MISMATCH | lib/services/admob_provider.dart:15 | OPEN — Play Console action | AdMob is intentionally integrated. Source code cannot inspect the submitted Data safety form. Reconcile the live form against google-play-data-safety-inventory.md, the exact release AAB SDK versions, and actual backend/runtime data flows. |
| ANDROID-ADVERTISING-ID | .app-review-readiness.json:20 | OPEN — Play Console declaration action; related to the Data safety item above | The latest merged release manifest intentionally includes `com.google.android.gms.permission.AD_ID` and Android AdServices ID / attribution / topics permissions through the Mobile Ads SDK. Do not claim Advertising ID is disabled. Confirm the Play Console Advertising ID declaration and the corresponding Device or other IDs / advertising-purpose entries against the actual SDK configuration. The manifest permission's presence is not proof that every permitted collection is occurring. |
| BOTH-SECURE-STORAGE | lib/l10n/app_localizations_en.dart:7009 | False positive (scanner match); persistence itself is intentional and protected | The scanner matched generated English privacy-policy copy, not a credential write. Since 2026-12-08 the auth service intentionally persists a NIARIM login session — last account ID, email, display name and the backend-issued session token — in platform secure storage (`flutter_secure_storage`, Keystore-backed on Android), never in SharedPreferences; the Google ID token itself is not persisted, and the server stores only the session token's SHA-256 hash. Explicit logout clears the device copy and revokes the server record. The repository guard check was rewritten the same day to verify this boundary (secure storage present, SharedPreferences absent from the auth service) instead of the former no-persistence premise. |
| BOTH-UNSAFE-DEEPLINK | android/app/src/main/AndroidManifest.xml:38 | False positive for web App Links | The exported activity is the launcher and accepts user-selected .niashare files through Android content:// URIs. It declares no BROWSABLE custom web URI scheme. Notification routes are separately allowlisted in-app routes. A new manifest check ensures no custom browsable scheme is introduced accidentally. |
| ANDROID-RUNTIME-PERMISSIONS | android/app/src/main/kotlin/com/niarim/niarim/CommunityNotices.kt:166 | False positive for the flagged native display path | CommunityNotices checks areNotificationsEnabled(), POST_NOTIFICATIONS, and PERMISSION_GRANTED before posting. The activity has a runtime permission request path for a pending notification. Flutter's FCM flow also asks only after sign-in and does not register a token after denial. A new source check guards the native permission flow. |

## Medium findings

| Rule | Result | Evidence / remaining action |
|---|---|---|
| FLUTTER-NO-IOS-RUNNER-FOUND | Not applicable | This release workstream targets Android only. No iOS submission is being prepared. |
| ANDROID-ACCESSIBILITY-SCANNER | False positive | The reported lib/services/ad_modal_visibility_observer.dart is a NavigatorObserver; it defines no widget, interactive control, or fixed-size touch target. A new source check guards that file's observer-only role. |
| GOOGLE-12-TESTER-RULE | Not applicable (organization account) — final Play Console confirmation only | The rule applies only to personal developer accounts created after 2023-11-13. NIARIM's Play Console account is an organization account (MIRANIMA), so the 12-tester / 14-day closed test is not required; confirm the account-type display in Play Console once before submission. |

## Scanner artifact interpretation

- Latest app-store-compliance run 48199430249 (2026-12-09, commit `7f653aea`): 0 Critical, 7 High, 3 Medium. Five High findings are source-level false positives; `GOOGLE-DATASAFETY-MISMATCH` and `ANDROID-ADVERTISING-ID` are related Play Console declaration tasks, not proof of a new source-code defect.
- playcheck: 0 Critical, 0 Warning, 1 Info (MC001 Exported Activity: MainActivity). The launcher must be exported; the activity also accepts user-selected `.niashare` files. The scanner JSON reports 2/3 checks passed and 1 failed because it counts the INFO finding as a failed checker. This is not a Critical/Warning policy finding.
- NIARIM-specific release basics: 27/27 passed in run 48199430249 (2026-12-09, commit `7f653aea`). The guard verifies that the NIARIM session token is kept only in platform-protected storage, is not written to SharedPreferences, and that the Google ID token is not persisted. The manual review record was read as 0 of 7 attestations completed, correctly leaving the release unapproved. The complete artifact is available from [GitHub Actions run 48008140682](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48008140682).

## Remaining non-automatable release checks

These cannot be truthfully marked complete from repository source alone:

1. Complete and save the Play Console Data safety form from the actual release SDK inventory and the worksheet in google-play-data-safety-inventory.md.
2. Confirm the organization account-type display in Play Console (the 12-person / 14-day closed test applies only to new personal accounts and is not required for NIARIM).
3. Enter/verify reviewer access, content rating, target audience, ads declaration, store listing and localized assets in Play Console.
4. License-tester billing tests completed on 2026-12-05: monthly purchase and grant, cancellation and expiry, yearly purchase and grant, developer refund and revocation. Still to test on the release candidate: restore after reinstall, restore after account switch, and reviewer reachability of the purchase flow.
5. Test in-app and external account deletion against a real test account and verify the server-side erasure outcome.
6. Test UMP consent, ad requests, Android 13+ notification permission/denial, and .niashare import (including malformed/oversized files) on release-signed Android devices.
7. Upload the signed AAB, inspect Play's pre-launch report, and verify package/signing identity and developer verification status.

A static scan is not Google Play approval. The official Play Console declarations and release-device checks above remain required.


## Fresh scan on the 2026-12-08 follow-up commit

A new scan was completed on commit `1d887d3327533eadf6aa10fa0861444d9414fe06` in [GitHub Actions run 48036487936](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48036487936).

- `app-store-compliance` v2.5.7: exit code 0, 0 Critical, 6 High, 3 Medium. The six High matches are the five source-level false positives documented above plus the genuine Data safety / Play Console reconciliation task. The three Medium matches are the non-applicable iOS runner check, the already-reviewed observer-only accessibility match, and the closed-testing rule that does not apply to the organization's Play developer account (confirm the account-type display in Console before submission).
- `playcheck` v0.1.0: exit code 0, 0 Critical, 0 Warning, one INFO-only MC001 exported-launcher review note. The report contains 3 checks, 2 passed and 1 informational finding; the informational finding is not a build or policy failure.
- NIARIM release basics: 27/27 passed, 0 failed.
- The scanner copied the manual attestation record: 0/7 completed. All seven remain open; do not change them to complete without the account/build/runtime evidence they require.

The scanner's dated rule pack also lists upcoming legal/regulatory dates. These are not findings about NIARIM's applicability. Determine distribution territories, user age groups and service scope before deciding whether each regional law applies; obtain qualified legal review where necessary. In particular, do not treat the scanner's jurisdiction-wide deadline list as proof that NIARIM is subject to every listed law.

The uploaded artifact is `google-play-compliance-48036487936` (run 48036487936, artifact SHA-256 `a32e758c494718f927850e029b4fcac97a0f42eeee95e542e43c9709a7c49510`). It contains the raw scanner logs and machine-readable playcheck report.


## Fresh scan confirmation (2026-12-08, run 48038137504)

Latest inspected artifact: [GitHub Actions run 48038137504](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48038137504), commit `25c78f8c74c02c1e668466172a9c8f577712dfb8`.

- `app-store-compliance v2.5.7`: exit 0; 0 Critical, 6 High, 3 Medium. The six High rules are the same set above; five remain source-level false positives and `GOOGLE-DATASAFETY-MISMATCH` remains an open Play Console reconciliation.
- `playcheck v0.1.0`: exit 0; 0 Critical, 0 Warning, one INFO-only MC001 for the exported launcher `MainActivity`. This is the expected Android launcher entry point.
- NIARIM release basics: 27/27 passed, 0 failed.
- `.app-review-readiness.json`: manual attestations remain 0/7; no human / Play Console item was marked complete.

The scanner's legal-deadline notices are jurisdiction- and distribution-dependent playbook alerts, not findings that establish NIARIM is subject to every listed law. Applicability requires confirming actual target countries, intended age groups, service model and legal scope. This scan is source preflight evidence, not Play approval.


## Fresh scan and merged-manifest guard (2026-12-08, run 48041550979)

Latest scan artifact: [GitHub Actions run 48041550979](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48041550979), commit 7862bf4b6ccd857aea00fa6fa7e75c1930f86157.

- app-store-compliance v2.5.7: exit 0, 0 Critical, 6 High, 3 Medium. The six High rules are unchanged: five source-level false positives already described above, plus the genuine GOOGLE-DATASAFETY-MISMATCH requiring final Play Console reconciliation.
- playcheck v0.1.0: exit 0, 0 Critical, 0 Warning, one INFO-only MC001 for exported MainActivity. The finding is an informational review note, not a Critical or Warning.
- NIARIM release basics: 27/27 passed, 0 failed.
- Manual review record: 0/7 attested; all seven account/build/runtime checks remain open.
- The release merged-manifest generation and the new privacy/exported-component allowlist guard both passed. The guard confirms API 36 target, expected AD_ID / AdServices declarations, FCM auto-init false, Firebase Analytics collection false, no coarse/fine location permissions, no BROWSABLE web deep link, backup and cleartext protections, and eight reviewed exported components.

The first guard attempt in run 48040947071 failed only because the expected Google Sign-In RevocationBoundService class name in the new allowlist was mistyped. The log identified the actual merged-manifest class and its explicit permission; the allowlist was corrected and the new run passed. No app manifest or permission was weakened to bypass the check.

This remains source/CI evidence only. The legal-deadline notices in the scanner output are territory- and service-scope-dependent alerts, not proof that every listed law applies to NIARIM.


## Latest static preflight on current app-source checkpoint (2026-12-08)

The most recent completed scan is run 48056829473 on commit 519a2bc56dbb32b732a222dc5aad70e220f2c046. It reports app-store-compliance v2.5.7 exit 0 (0 Critical / 6 High / 3 Medium), playcheck v0.1.0 exit 0 (0 Critical / 0 Warning / 1 INFO-only MC001), and NIARIM release basics 27/27. The six High findings are the five already-triaged source-level false positives plus the genuine GOOGLE-DATASAFETY-MISMATCH requiring Play Console reconciliation. The three Medium findings remain iOS runner absent (Android-only), accessibility fixed-dimension match (observer / no interactive target), and account-type-dependent 12-tester requirement. The scanner output is not Play approval.

The subsequent current-head signed AAB build run 48057495951 includes the same application source checkpoint plus workflow-only validation changes. APK/AAB builds and signatures passed; bundletool validation and the AAB-embedded manifest guard passed; the AAB artifact was downloaded and checksum-verified. Manual attestations remain 0/7. The full Flutter suite run 48056343539 has analyzer success and test shards still running/queued; do not mark the suite passed until all shards conclude.


## Fresh-scan requirement after subsequent source changes (2026-12-08)

The scan in run 48056829473 predates later app-source changes: commit 220343b322 updated blocked-author detail/player behavior, commit 5cc8258e2a adjusted the timeline player control, and commit 3c7334cab2 moved the child-safety link text into the seven-locale ARB. The previously verified AAB (run 48057495951) also predates these changes and must not be treated as the current-source bundle. Re-run both static scanners against the latest `dev_branch` head and then rebuild the signed AAB after the corrected full Flutter readiness suite completes. Existing scanner counts remain historical until that new scan succeeds.

## Previous source-head recheck — 2026-12-09

The Google Play compliance workflow was rerun on the current dev_branch HEAD 7f653aea9a6b564eeaa58c8143d9ecd9f2918e8b in [run 48199430249](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48199430249). Both jobs completed successfully:

- Static Android / Google Play preflight: app-store-compliance v2.5.7 reported 0 Critical / 7 High / 3 Medium; playcheck v0.1.0 reported 0 Critical / 0 Warning / 1 INFO-only MC001 for the intentionally exported launcher/file-import activity.
- NIARIM-specific release basics: 27/27 passed.
- Android release SDK inventory and merged manifest resolution both completed; the release runtime dependency graph and manifest guard were uploaded as artifact niarim-release-sdk-inventory-48199430249.
- Manual attestations remain 0/7. The run does not save Play Console declarations or test the signed app on a physical device.

The seven High findings are the five source-level false positives already described above plus two related advertising-disclosure checks: GOOGLE-DATASAFETY-MISMATCH and ANDROID-ADVERTISING-ID. The latest merged manifest contains com.google.android.gms.permission.AD_ID and Android AdServices ID / attribution / topics permissions, so the Play Console Advertising ID declaration and Data safety answers must be reconciled with the resolved Mobile Ads SDK and the worksheet. Do not claim Advertising ID collection is disabled. The permission is a manifest capability and does not, by itself, prove that every possible collection is taking place.

The three Medium items remain: iOS runner absent (not applicable to this Android release), the observer-only accessibility match (false positive), and the 12-tester/14-day closed-test rule (documented as not applicable to the organization's Play developer account but account type still requires confirmation in Play Console).

This recheck supersedes the earlier “latest inspected report” reference at the top of this file. It remains a static source preflight, not Play approval.
## Latest source-head confirmation — 2026-12-09

The current branch checkpoint 226db23bd195932cdd5289730d20503b714ec8f4 was checked by [Google Play compliance run 48201936850](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48201936850), which completed successfully. Both workflow jobs succeeded, including releaseRuntimeClasspath resolution, merged-release-manifest generation, the privacy/exported-component guard, and both pinned scanners.

Latest report counts are unchanged: app-store-compliance v2.5.7 = 0 Critical / 7 High / 3 Medium; playcheck v0.1.0 = 0 Critical / 0 Warning / 1 INFO-only MC001; NIARIM release basics = 27/27 passed. Manual attestations remain 0/7 for 1.0.0 (7).

Artifacts from the latest run: google-play-compliance-48201936850 (artifact ID 16237001738) and niarim-release-sdk-inventory-48201936850 (artifact ID 16235503075). The scanner output again identifies five High source-level false positives plus the two related Play Console advertising-disclosure checks described above. This does not attest the Console forms, physical-device flows, or Play approval.

## Latest scan confirmation — 2026-12-09 (run 48232770922)

- app-store-compliance v2.5.7: exit 0; 0 Critical, 7 High, 3 Medium. The five source-level false positives remain BOTH-PLACEHOLDER, BOTH-SUBSCRIPTION-HARD-CANCEL, BOTH-SECURE-STORAGE, BOTH-UNSAFE-DEEPLINK, and ANDROID-RUNTIME-PERMISSIONS. The two actual open declarations remain GOOGLE-DATASAFETY-MISMATCH and ANDROID-ADVERTISING-ID.
- playcheck v0.1.0: exit 0; 0 Critical, 0 Warning, one INFO-only MC001 for the intentionally exported MainActivity (launcher / selected file import).
- NIARIM-specific release basics: 27/27 passed.
- Resolved SDK inventory and merged-manifest privacy / exported-component guard: passed; see docs/google-play-data-safety-inventory.md for exact versions and the unsigned inventory manifest caveat.
- Manual Play attestations remain 0/7. The scan does not test a release app on a physical device or enter the Play Console forms.
- Artifact: `google-play-compliance-48232770922`, ID `16251360252`.

Later commits after this inspected checkpoint changed only the compliance workflow concurrency behavior and readiness documentation; the app-source checkpoint remains unchanged. A newer compliance run is queued after the workflow concurrency fix so SDK inventory is not cancelled by a subsequent documentation-only push.

## Latest source-head scan and administrative deadline review — 2026-12-09

The latest workflow [48232964461](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48232964461) completed successfully on `dev_branch` commit `07231e3406497d56741f7c55fa64b01d45bcd0a5`. Both static scanner and Android release SDK / merged-manifest jobs succeeded. The static report confirms:

- app-store-compliance v2.5.7: 0 Critical code risks, 7 High findings, 3 Medium findings. Five Highs are the known source-level false positives (BOTH-PLACEHOLDER, BOTH-SUBSCRIPTION-HARD-CANCEL, BOTH-SECURE-STORAGE, BOTH-UNSAFE-DEEPLINK, ANDROID-RUNTIME-PERMISSIONS). Two are Play Console disclosures still requiring action: GOOGLE-DATASAFETY-MISMATCH and ANDROID-ADVERTISING-ID.
- playcheck v0.1.0: 0 Critical, 0 Warning, one INFO-only MC001 for the exported launcher / file-import MainActivity.
- NIARIM release basics: 27/27 passed, 0 failed.
- Android release dependency resolution and merged-manifest privacy / exported-component guard completed successfully. Artifact `niarim-release-sdk-inventory-48232964461` (ID `16250044843`).
- Seven Play Console / release-device attestations remain 0/7. A static pass is not a release approval.

The three Medium items remain FLUTTER-NO-IOS-RUNNER-FOUND (not applicable to the Android release), ANDROID-ACCESSIBILITY-SCANNER (the matched file is a NavigatorObserver, not an interactive control), and GOOGLE-12-TESTER-RULE (account-type-dependent; the organization-account rationale is documented, but confirm the actual account type in Console).

### Regulatory deadline output is separate from code findings

The scanner's dated rule pack contains 117 sources; its report notes that two sources were last verified more than 60 days before this run. Its jurisdictional deadline calendar is separate from the source-code findings above. Do not treat every territory's scheduled alert as applicable without checking NIARIM's actual distribution countries, intended age groups, UGC / subscription model and legal scope.

Two global administrative tasks merit explicit tracking for this Japan-first release:

- Android developer verification: Google says global rollout begins in January 2027 and will expand gradually to certified Android devices. Google Play developers should check each package's registration status in Play Console and register any app not already registered, including apps distributed outside Play. This is not a January 1 hard cutoff; follow the rollout and current Console status. Official guidance: https://developer.android.com/blog/posts/android-developer-verification-2027 and https://developer.android.com/developer-verification/.
- Play Console trader / non-trader declaration: all active developer accounts must submit the declaration by 2027-02-01 regardless of app distribution region. The declaration must reflect actual commercial activity. The fact that NIARIM is planned to monetize through ads / IAP does not authorize the assistant to choose the legal status; the account owner must assess and submit a truthful declaration. Official Japanese help: https://support.google.com/googleplay/android-developer/answer/17594752?hl=ja.

These account tasks are not Android source defects and cannot be completed by a GitHub scan. The exact Play Console state remains unverified.
## Newest workflow confirmation — 2026-12-09 (run 48232964461)

The latest static scan and release SDK / merged-manifest inventory completed successfully on branch checkpoint `07231e3406497d56741f7c55fa64b01d45bcd0a5`: [GitHub Actions run 48232964461](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48232964461). The workflow was changed to keep the SDK inventory alive rather than cancelling a running release manifest audit when another push arrives.

Exact findings from the downloaded report:

- app-store-compliance v2.5.7: 0 Critical code risks, 7 High, 3 Medium. High: five existing source-level false positives (font catalog placeholder, popup cancellation callback, generated privacy-policy copy matched as SharedPreferences credential storage, selected `.niashare` content URI import mistaken for web deep link, and notification permission path with explicit runtime checks), plus two open Console disclosure tasks (AdMob Data safety and Advertising ID). Medium: missing iOS runner (not applicable for this Android-only release), observer-only accessibility match, and account-type-dependent 12-tester rule.
- playcheck v0.1.0: 0 Critical, 0 Warning, one INFO-only MC001 for `MainActivity` being exported as the launcher and selected `.niashare` file-import activity. Its JSON marks 2/3 checks passed and the one INFO finding as failed; that is not a Critical or Warning finding.
- NIARIM release basics: 27/27 passed, 0 failed.
- Android release SDK inventory and merged-manifest guard: both jobs completed successfully; artifact ID `16250044843`.
- Compliance report artifact ID `16249704729`; manual attestations remain 0/7.

The app-store scanner also emits a separate regulatory-deadline calendar. Its `CRITICAL` / `HIGH` date labels are not severity ratings for NIARIM code findings and do not establish jurisdictional applicability. The pack contains 117 dated sources and notes that two sources were last verified more than 60 days earlier. Determine distribution countries, age groups, UGC and payment service scope, and then verify the current law / counsel where necessary.

Two global administrative milestones were confirmed against current official sources:

- Android developer verification global rollout begins in January 2027 and expands gradually. Google Play developers should check package registration status in Play Console and register any app not already registered. There is no single January 1 hard deadline in the current announcement. Sources: https://developer.android.com/blog/posts/android-developer-verification-2027 and https://developer.android.com/developer-verification/.
- Existing Google Play developer accounts must declare trader / non-trader status by 2027-02-01, irrespective of distribution country. The declaration is based on actual commercial activity under EEA / UK rules; do not infer a category from the developer's location. Source: https://support.google.com/googleplay/android-developer/answer/17594752?hl=ja.

Neither account milestone is visible to a repository scanner. Check and complete them in the actual Play Console / Android developer verification UI; no status has been attested here.