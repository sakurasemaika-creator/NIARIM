# NIARIM Android / Google Play scan finding triage

Reviewed: 2026-12-08  
Latest inspected report: GitHub Actions run 47999432821 (2026-12-08, Google Play compliance #332, push-triggered)  
Inspected commit: babf0b07fd93797c2670ad189cd87fb2fc420c1f  
Rule pack: app-store-compliance v2.5.7 and playcheck v0.1.0

This is a source-level review of the exact findings in the uploaded CI artifact. It does not attest to Play Console declarations, production network traffic, or release-device behavior.

## High findings

| Rule | Scanner location | Result | Evidence / remaining action |
|---|---|---|---|
| BOTH-PLACEHOLDER | assets/font_catalog/font_catalog.json:95 | False positive | The match is a real Google Fonts family entry in the downloaded font catalogue, not sample copy or placeholder text. The catalogue records a official Google Fonts or Noto CJK source URL, family name, filename, licence and byte size. A new repository check validates the catalogue schema and unique IDs. |
| BOTH-SUBSCRIPTION-HARD-CANCEL | lib/widgets/secondary_click_menu.dart:111 | False positive | The matched button.onCanceled?.call() is Flutter's callback when a popup menu is dismissed. It is unrelated to subscription cancellation. PremiumScreen exposes premiumCancelSubscriptionButton, calls premium.cancelPlaySubscription(), and links to Google Play subscription management. A new repository check guards these paths. |
| GOOGLE-DATASAFETY-MISMATCH | lib/services/admob_provider.dart:15 | OPEN — Play Console action | AdMob is intentionally integrated. Source code cannot inspect the submitted Data safety form. Reconcile the live form against google-play-data-safety-inventory.md, the exact release AAB SDK versions, and actual backend/runtime data flows. |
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

- app-store-compliance: 0 Critical, 6 High, 3 Medium. Five High findings are source-level false positives; Data safety remains a genuine Play Console confirmation.
- playcheck: 0 Critical, 0 Warning, 1 Info (MC001 Exported Activity: MainActivity). The launcher must be exported; the activity also accepts user-selected .niashare files. The scanner's summary says 2/3 checks passed and 1 failed because it counts an INFO finding as a failed checker. This is not a Critical/Warning policy finding.
- NIARIM-specific release basics: 27/27 passed in the inspected artifact from run 47999432821 (2026-12-08, commit babf0b07). The preceding run 47999001817 (commit 494ff4b0) stood at 26/27 because the repository guard `Google OAuth tokens are not persisted by the auth service` still carried the no-persistence premise from before the intentional secure-storage login session added on 2026-12-08; the guard was rewritten to verify the new boundary (session credential only in platform secure storage, never SharedPreferences, no persisted Google ID token) and passes as `Login session token is kept only in platform-protected storage`. The earlier 27/27 results (2026-12-07) describe the pre-session code and must not be cited for the current tree. The manual review record was also read by the scanner: 0 of 7 attestations completed, correctly leaving the release unapproved.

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
