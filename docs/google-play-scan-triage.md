# NIARIM Android / Google Play scan finding triage

Reviewed: 2026-12-07  
Scan commit: 972c610fb4a2617dda07cd793735913430ed9517  
Rule pack: app-store-compliance v2.5.7 and playcheck v0.1.0

This is a source-level triage of the exact findings in the CI report. It does not replace Play Console declarations, runtime tests, or legal review.

## High findings

| Rule | Scanner location | Triage | Evidence / remaining action |
|---|---|---|---|
| BOTH-PLACEHOLDER | assets/font_catalog/font_catalog.json:95 | False positive | The file is the real Google Fonts download catalogue. Its real family name Noto Color Emoji contains the letters "lorem" across the word boundary, which trips a substring-based placeholder detector. The catalogue entries use real Google Fonts source URLs and list their licences. No sample text or placeholder asset was found. |
| BOTH-SUBSCRIPTION-HARD-CANCEL | lib/widgets/secondary_click_menu.dart:111 | False positive | The matched button.onCanceled?.call() is Flutter's callback for dismissing a popup menu, not a subscription cancellation path. NIARIM's Premium screen has a self-service cancellation action and a direct Google Play subscription-management link. The real Play test-track cancellation flow remains to be tested. |
| GOOGLE-DATASAFETY-MISMATCH | lib/services/admob_provider.dart:15 | OPEN — Play Console manual verification | AdMob is intentionally integrated. The source scan cannot see the submitted Data safety form. Complete it from the app + SDK + backend inventory in google-play-data-safety-inventory.md, then compare each disclosure with the live Play Console form. |
| BOTH-SECURE-STORAGE | lib/l10n/app_localizations_en.dart:6916 | False positive | The matched source is generated English privacy-policy copy describing the Firebase device notification token; it is not a credential write. The application source does not persist Google ID/access tokens in SharedPreferences. The Google Sign-In SDK supplies identity tokens to the app; NIARIM's cancellation purchase token is held in memory and the backend retains only its SHA-256 hash. |
| BOTH-UNSAFE-DEEPLINK | android/app/src/main/AndroidManifest.xml:60 | False positive for App Links | The manifest scheme is Android's content URI scheme for opening user-selected .niashare files. It is not a custom web deep link and it does not claim an HTTP(S) website domain. The niarim://widget value in native code is only the data on an explicit, package-targeted widget PendingIntent; it is not declared as an exported URI intent filter. Keep the content import flow covered by malformed-file and URI-permission tests. |
| ANDROID-RUNTIME-PERMISSIONS | android/app/src/main/kotlin/com/niarim/niarim/CommunityNotices.kt:166 | False positive based on adjacent Flutter permission flow | Native notification display checks POST_NOTIFICATIONS before posting and returns without displaying when permission is missing. Flutter requests notification permission only after sign-in and handles a denied result by not registering the token. Confirm actual Android 13+ permission prompt/denial behavior in the release test track. |

## Medium findings

| Rule | Triage | Evidence / remaining action |
|---|---|---|
| FLUTTER-NO-IOS-RUNNER-FOUND | Not applicable to this Android submission | NIARIM's current submission target is Android. No iOS build is being prepared in this workstream. |
| ANDROID-ACCESSIBILITY-HIGHCONTRAST | Partly addressed; manual review remains | The widget's initial fallback text color is now a named Android color resource rather than a literal in the layout. After the widget initializes, native RemoteViews code applies the per-widget foreground/background colors saved by the app. Verify contrast and readability on actual launchers, including when the widget has not yet been refreshed. |
| ANDROID-ACCESSIBILITY-SCANNER | False positive | The reported line is a comment in AdModalVisibilityObserver; that class tracks popup routes and does not define an interactive control or touch-target dimension. |
| GOOGLE-12-TESTER-RULE | OPEN — developer-account-specific | Applies only to personal developer accounts created after 2023-11-13. Verify the account type and creation date in Play Console. If it applies, complete 12 continuously opted-in closed testers for 14 consecutive days before requesting production access. |

## CI result interpretation

- NIARIM-specific release checks: 18/18 passed.
- Both scanner processes completed successfully and their reports were uploaded.
- The playcheck JSON listed zero findings and zero critical/warning findings. Its summary marked one checker as failed without emitting a finding; this is a scanner-level status, not a reported violation.
- app-store-compliance reported zero critical findings. Its High/Medium results above are not all defects; the Data safety form and account-specific testing requirement remain genuinely open.

## Explicitly not attested by this document

The live Data safety form, Play Console account type/creation date, reviewer credentials, store listing assets, upload certificate, Play test purchases/cancellation, production privacy/deletion URLs, and real-device runtime behavior still require separate verification.
