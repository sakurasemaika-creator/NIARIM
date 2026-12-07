# NIARIM Android / Google Play scan finding triage

Reviewed: 2026-12-07  
Latest verified scan: 47774166390 (2026-12-07 07:44 UTC)  
Initial finding locations: scan commit 972c610fb4a2617dda07cd793735913430ed9517  
Rule pack: app-store-compliance v2.5.7 and playcheck v0.1.0

This is a source-level triage of the exact findings in the CI report. It does not replace Play Console declarations, runtime tests, or legal review.

## High findings

| Rule | Scanner location | Triage | Evidence / remaining action |
|---|---|---|---|
| BOTH-PLACEHOLDER | assets/font_catalog/font_catalog.json:95 | False positive | The file is the real Google Fonts download catalogue. Its real family name Noto Color Emoji contains the letters "lorem" across the word boundary, which trips a substring-based placeholder detector. The catalogue entries use real Google Fonts source URLs and list their licences. No sample text or placeholder asset was found. |
| BOTH-SUBSCRIPTION-HARD-CANCEL | lib/widgets/secondary_click_menu.dart:111 | False positive | The matched button.onCanceled?.call() is Flutter's callback for dismissing a popup menu, not a subscription cancellation path. NIARIM's Premium screen has a self-service cancellation action and a direct Google Play subscription-management link. The real Play test-track cancellation flow remains to be tested. |
| GOOGLE-DATASAFETY-MISMATCH | lib/services/admob_provider.dart:15 | OPEN — Play Console manual verification | AdMob is intentionally integrated. The source scan cannot see the submitted Data safety form. Complete it from the app + SDK + backend inventory in google-play-data-safety-inventory.md, then compare each disclosure with the live Play Console form. |
| BOTH-SECURE-STORAGE | lib/l10n/app_localizations_en.dart:6932 | False positive | The matched source is generated English privacy-policy copy describing the Firebase device notification token; it is not a credential write. The application source does not persist Google ID/access tokens in SharedPreferences. The Google Sign-In SDK supplies identity tokens to the app; NIARIM's cancellation purchase token is held in memory and the backend retains only its SHA-256 hash. |
| BOTH-UNSAFE-DEEPLINK | android/app/src/main/AndroidManifest.xml:60 | False positive for App Links | The manifest scheme is Android's content URI scheme for opening user-selected .niashare files. It is not a custom web deep link and it does not claim an HTTP(S) website domain. The niarim://widget value in native code is only the data on an explicit, package-targeted widget PendingIntent; it is not declared as an exported URI intent filter. Keep the content import flow covered by malformed-file and URI-permission tests. |
| ANDROID-RUNTIME-PERMISSIONS | android/app/src/main/kotlin/com/niarim/niarim/CommunityNotices.kt:166 | False positive based on adjacent Flutter permission flow | Native notification display checks POST_NOTIFICATIONS before posting and returns without displaying when permission is missing. Flutter requests notification permission only after sign-in and handles a denied result by not registering the token. Confirm actual Android 13+ permission prompt/denial behavior in the release test track. |

## Medium findings

| Rule | Triage | Evidence / remaining action |
|---|---|---|
| FLUTTER-NO-IOS-RUNNER-FOUND | Not applicable to this Android submission | NIARIM's current submission target is Android. No iOS build is being prepared in this workstream. |
| ANDROID-ACCESSIBILITY-HIGHCONTRAST | Resolved at source level; real-device review remains | Both `widget_artwork.xml` and `widget_shortcut.xml` use the shared `@color/widget_fallback_foreground` resource rather than hardcoded white. The finding no longer appears in the latest scan. After initialization, native RemoteViews code applies each widget's saved foreground/background colors. Verify contrast and readability on actual launchers, including before the first refresh. |
| ANDROID-ACCESSIBILITY-SCANNER | False positive | The reported line is a comment in AdModalVisibilityObserver; that class tracks popup routes and does not define an interactive control or touch-target dimension. |
| GOOGLE-12-TESTER-RULE | OPEN — developer-account-specific | Applies only to personal developer accounts created after 2023-11-13. Verify the account type and creation date in Play Console. If it applies, complete 12 continuously opted-in closed testers for 14 consecutive days before requesting production access. |

## CI result interpretation

- NIARIM-specific release checks: 18/18 passed.
- Both scanner processes completed successfully and their reports were uploaded.
- The playcheck JSON listed zero findings and zero critical/warning findings. Its summary marked one checker as failed without emitting a finding; this is a scanner-level status, not a reported violation.
- app-store-compliance reported zero critical findings. Its High/Medium results above are not all defects; the Data safety form and account-specific testing requirement remain genuinely open.


## Latest scanner run (2026-12-07 07:44 UTC)

- Run: https://github.com/sakurasemaika-creator/NIARIM/actions/runs/47773904092 — workflow Success; both scanners and the NIARIM-specific check completed.
- `app-store-compliance`: 0 Critical, 6 High, 3 Medium. The High findings are the same items triaged above; Data Safety remains the one real Play Console confirmation. The widget high-contrast finding disappeared after both widget layouts switched to the shared color resource.
- `playcheck`: 0 Critical, 0 Warning, 1 Info finding. The Info finding is `MC001 Exported Activity: MainActivity`. The launcher activity must be exported to appear in the launcher, and it intentionally receives user-selected `.niashare` files. The manifest also limits the receiver to the `VIEW` action and default category; verify malformed-file and URI-grant handling in release-device tests.
- `playcheck` JSON reports 3 checkers, 2 passed and 1 failed because the manifest validator's implementation treats every finding (including severity INFO) as a failed checker. Its sole finding is `MC001 Exported Activity: MainActivity` at `app/src/main/AndroidManifest.xml:17`; it is severity INFO, with zero Critical and zero Warning findings. The manifest exports the launcher activity and intentionally receives user-selected `.niashare` files. This is a tool-result accounting quirk, not a scanner execution failure or a Play policy violation.
- NIARIM-specific release basics: 18/18 passed.

## Explicitly not attested by this document

The live Data safety form, Play Console account type/creation date, reviewer credentials, store listing assets, upload certificate, Play test purchases/cancellation, production privacy/deletion URLs, and real-device runtime behavior still require separate verification.
