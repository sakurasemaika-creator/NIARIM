# NIARIM Google Play Data safety inventory (preparation worksheet)

Reviewed against the repository privacy policy and current Android/Flutter integrations: 2026-12-09 (login-session persistence added the same day; see the session rows below).

**Do not paste this worksheet as a completed Data safety declaration.** Google defines collection to include information sent off-device by app libraries/SDKs, even when it goes directly to a third party. Sharing has its own definition and exceptions. The developer must make the final declarations in Play Console and keep them consistent with actual runtime behavior and SDK versions.

## Locked package versions and SDK facts

The current `pubspec.lock` pins these Flutter packages:

| Flutter package | Locked version | Note |
|---|---:|---|
| `google_mobile_ads` | 7.0.0 | Flutter plugin; the native Android Mobile Ads SDK is resolved transitively by Gradle. Confirm its exact version from the release build's resolved dependency report before completing the form. |
| `google_sign_in` | 7.2.0 | Google account sign-in and ID-token access. |
| `firebase_core` | 4.15.2 | Firebase initialization. |
| `firebase_messaging` | 16.7.1 | Push delivery; Firebase Installations is a transitive dependency. |
| `in_app_purchase` | 3.3.0 | Google Play Billing integration. |
| `flutter_secure_storage` | 10.3.4 | Platform-protected on-device storage for the NIARIM login session (see below). |

### Google Mobile Ads SDK: automatic collection and sharing

Google's current Android Data safety disclosure for the Google Mobile Ads SDK says that the SDK automatically collects **and shares** the following data for advertising, measurement, analytics and fraud prevention:

- **IP address**, which Google may use to estimate a device's approximate/general location.
- **App interactions**, including app launches, taps and video views.
- **Diagnostic information**, including crash logs, app launch time, hang rate and energy usage.
- **Device and account identifiers**, including Android Advertising ID, App Set ID and, where applicable, other identifiers associated with accounts on the device.

Google says this data is encrypted in transit using TLS. Advertising ID collection can be disabled through SDK/manifest configuration, so inspect the merged release manifest and resolved native dependency report rather than assuming it is enabled or disabled from the main manifest alone. NIARIM currently uses UMP consent; ad-personalization choices do not, by themselves, mean that all SDK collection described above is stopped.

For the current form, map each data type to Google's latest categories and purposes. IP-derived location may map to Approximate location; app interactions to App interactions; crash/performance data to Crash logs / Diagnostics; Advertising ID and App Set ID to Device or other IDs. Confirm the exact choices in the live Play Console questionnaire and the app's actual SDK configuration.

Official source: https://developers.google.com/admob/android/privacy/play-data-disclosure?hl=en

### Firebase Cloud Messaging and Firebase Installations

Google's Firebase Android Data safety page says:

- FCM automatically collects the **app version** and the **Firebase user agent**.
- FCM depends on Firebase Installations, which creates a per-installation **Firebase Installation ID (FID)**. Google describes the FID as not uniquely identifying a user or a physical device.
- The Firebase user agent includes device/OS/app-SDK metadata and is used internally by Google for platform and version adoption; Google says it is not linked to a user or device identifier.
- NIARIM separately asks users to enable Work Plaza notifications. Only after that opt-in does the app register/send the FCM registration token to NIARIM's backend for notification delivery.

Review app/device identifiers and app-info/diagnostic categories based on Google's current definitions. Do not conflate the Google-generated FID or user agent with NIARIM's backend notification token.

Official source: https://firebase.google.com/docs/android/play-data-disclosure

### YouTube API policy consent evidence

NIARIM already implements a versioned legal-consent gate in `lib/widgets/legal_consent.dart`:

- The current Terms of Service / Privacy Policy version is `2026-12-08` (`kLegalDocumentsVersion`). The 2026-12-08 wording update is now reflected in the version gate; a device whose stored consent version is older is asked to agree again before the next Google sign-in, Work Plaza post, or Premium purchase. The app stores the agreed version and UTC timestamp locally. This is source-level evidence of the gate only: before submission, confirm on the release build that the exact current policy text and both links are presented and that declining blocks the protected action.
- The user must agree before Google sign-in, Work Plaza posting, or Premium purchase can continue.
- The agreement version and UTC agreement timestamp are stored locally; when the version changes, the next protected action asks the user to agree again.
- The dialog links directly to the Terms screen and the Privacy Policy screen.

Call sites were verified in `lib/screens/community/google_account_connect.dart`, `lib/screens/community/community_post_screen.dart` and `lib/screens/premium/premium_screen.dart`.

YouTube's current Developer Policies require a privacy policy that describes API data accessed, collected, stored, used and shared, and require user consent before accessing/acting on authorized data. The policy must be easy to access and link to YouTube's Terms and Google's Privacy Policy. NIARIM's policy identifies YouTube API Services and links both terms/policies; the versioned gate provides the user-acceptance mechanism. The exact scopes and user-facing choices for upload/edit actions must still be checked on a release device.

Official source: https://developers.google.com/youtube/terms/developer-policies

## App/backend data described by NIARIM's privacy policy

| Data / activity | Source and purpose described in NIARIM | Play Console review |
|---|---|---|
| Google account identifier, NIARIM User ID, email address | Google Sign-In is user-initiated for Work Plaza, Opals and Premium purchase verification. The backend uses the ID token to authenticate and associate the NIARIM ID; display name is not stored on the server (it is kept on-device in secure storage as part of the login session, below), and email is retained for moderation notices until account deletion. | Review under Personal info (email address and any account identifier that meets Google's definitions). The consent gate runs before sign-in. Check optional/required and deletion behavior. |
| Login session (device) | After Google sign-in, the app keeps the last account's Google account ID, email and display name plus the backend-issued NIARIM session token in platform secure storage (`flutter_secure_storage`) so login is restored on restart without an account chooser. Explicit logout clears it. The Google ID token itself is not persisted. | This is on-device storage of account identifiers and a credential. Judge explicitly whether it falls inside the email / user-ID declarations; it is not shared with third parties. Do not omit it from the review just because it stays on-device. |
| Login session record (server) | The backend stores only the SHA-256 hash of the session token with issued / last-used / expiry timestamps (365 days from issue or renewal, extended with use). The token itself is not stored server-side. Logout revokes it; account deletion removes it. | Review with the account-identifier / security purposes in the current form. Encrypted in transit; deletion on logout and account deletion. |
| User-generated work metadata | Posting accepts only videos exported inside NIARIM. The video file is sent to YouTube through the user's own Google account, never to NIARIM's server; Work Plaza stores YouTube video ID, title, statistics, publication date, tags and channel name/icon URL to show published works. | Review App activity and any other data types that apply to uploaded metadata. Actual drawing/project files are local unless a user explicitly exports/shares/uploads them. The app also remembers the on-device path of the exported video selected at post time (path string only, never sent to the server) so the owner can play their own scheduled/private works locally. |
| Community interactions | Reports, blocks, follows, bookmarks, reposts, tags, moderation status and related counts are stored for Work Plaza functions and safety. | Review the appropriate App activity / Other info data types and purposes based on the current form definitions. |
| Notification identifier | FCM automatically collects app version and Firebase user agent; Firebase Installations generates a per-installation FID. Separately, NIARIM sends the FCM registration token to its backend only after the user enables Work Plaza notifications. | Review Device or other IDs / App info and performance categories against Google's SDK form. Distinguish Google's FID/user agent from NIARIM's opt-in backend notification token. |
| Purchase/subscription metadata | Backend stores product ID, SHA-256 hash of the Google Play purchase token, verification outcome and expiry; no card number is collected by NIARIM. | Review Purchase history / Financial info definitions. Do not declare payment-card details as collected by NIARIM unless the runtime actually receives them. |
| Opal balances and history | Wallet balance, coin history, bonus/mission claims, gifts and redemption history are stored for the in-app rewards system. | Review Financial info or Other info definitions and the exact purposes available in the current form. |
| Rewarded-ad verification | AdMob SDK automatically collects and shares IP address, app interactions, diagnostics, and device/account identifiers; NIARIM's rewarded-ad server verification separately retains transaction ID, reward amount/time and a country code derived from IP (the IP itself is not stored by NIARIM). | Review Approximate location, App interactions, Diagnostics and Device or other IDs, plus the server-side reward record, using the current Google form's categories and purposes. |
| Moderation and reports | Report details, enforcement records and delivery of moderation notices are stored to operate and secure the community. | Review Personal info / App activity / Other info, depending on the actual fields. |
| Website inquiries | The official website form and direct support email send name, email, inquiry type/content, received timestamp and attachment metadata to NIARIM's Tokyo-region server for one year; attachment contents are not stored. | Determine whether the Play Data safety form applies to any in-app initiated web flow; do not assume website-only collection is part of Android app collection. |

## Third-party SDKs and APIs requiring their own current SDK review

| SDK / service | Source evidence | Confirm in the SDK's current disclosure |
|---|---|---|
| Google Mobile Ads / AdMob | google_mobile_ads, UMP consent gate, rewarded ads, banner ads | Advertising ID and other device/diagnostic data, purposes, personalization/consent choices, sharing, retention and deletion options. |
| Google Sign-In | google_sign_in | Identity/account data the SDK transmits, and the relationship between the Google identity and NIARIM's backend records. |
| Firebase Cloud Messaging + Firebase Installations | `firebase_messaging 16.7.1` (Firebase Installations is a transitive Android dependency) | FCM/Installations may automatically collect the app version, per-installation Firebase Installation ID (FID), and Firebase user agent (OS/device metadata, app install source, Firebase SDK names/versions). The FCM notification token is generated/registered only after a signed-in user enables Work Plaza notifications. Review how each item is classified in the current Play form. |
| Google Play Billing | in_app_purchase | Purchase and subscription information transmitted through Google Play; distinguish payment data held by Google from purchase tokens and entitlement data held by NIARIM. |
| YouTube Data API | Explicit upload and video-management flows | User-initiated video upload, channel metadata, permissions/scopes and data exchanged with Google/YouTube. |
| GitHub font download | Manual font download from Settings | IP address and requested font file metadata at download time. This is user-initiated; no artwork is sent. |

## SDK versions and Firebase opt-in behavior

The locked Flutter dependencies reviewed on 2026-12-07 include:

- Google Mobile Ads Flutter plugin: `google_mobile_ads 7.0.0`.
- Firebase Core: `firebase_core 4.15.2`.
- Firebase Cloud Messaging: `firebase_messaging 16.7.1` (Firebase Installations is a transitive Android dependency).
- Google Sign-In: `google_sign_in 7.2.0`.
- Google Play Billing: `in_app_purchase 3.3.0`.

Google's current Firebase Android disclosure lists app version and Firebase user agent for Cloud Messaging, and Firebase Installation ID plus Firebase user agent for Firebase Installations. The user agent can contain OS version, device name/model/brand/form factor, app installation source, and Firebase SDK names/versions. Google says the FID identifies an app installation, not uniquely a person or physical device, and the user agent is used internally without linkage to a user ID or device ID. These SDK disclosures are separate from the per-device FCM notification token, which NIARIM requests only after a signed-in user enables Work Plaza notifications. The main Android manifest explicitly sets FCM auto-init to false and disables Firebase Analytics collection; Firebase Analytics is not present in the current locked dependency graph.

When a signed-in user turns notifications off, NIARIM sends an authenticated request to remove the server-side token immediately. Login itself now persists across restarts through the NIARIM session described above; only an explicit logout ends it, which clears the on-device secure-storage session, revokes the server session record, disables FCM auto-init and deletes the device-side FCM token. A server-side notification-token record may remain until FCM reports it invalid on a later send or until its 180-day TTL expires. Account erasure removes the user's linked device token records and login sessions as part of the server-side deletion process.

Google's SDK disclosures describe the latest release of each SDK. Verify the exact native Android SDK versions included in the release AAB before finalizing Play Console answers.

## Local-only data to distinguish from off-device collection

NIARIM's drawing projects, frame data, local fonts/materials/brushes and ordinary editor settings are intended to remain on the device. Two on-device records deserve explicit classification rather than a blanket local-only label: the login-session identity/token in platform secure storage (account ID, email, display name, session token; cleared on logout) and the remembered exported-video file path for owner playback (path string only, never transmitted). Confirm no backup, crash, analytics, cloud-sync or telemetry path sends these data off-device in the release build. Do not mark locally stored data as collected merely because it exists on the device; Google's definition focuses on transmission off-device.

## Before completing the Play Console form

- [ ] Inspect the exact dependency lockfile and release AAB SDK inventory; review each third-party SDK's latest Data safety guidance.
- [ ] Verify the actual backend payloads and AWS records against Article 7 of the privacy policy.
- [ ] Check all user-initiated YouTube upload, external share, contact form and font download flows.
- [ ] Mark a data type optional only if every user can genuinely opt out or decline it without the primary functionality requiring it.
- [ ] Reconcile collection, sharing, purposes, retention, encryption in transit and deletion answers with the actual release build.
- [ ] Explicitly judge the login-session rows above (on-device identity/token in secure storage; server-side token hash and timestamps) against the email / user-ID declarations, and record the decision.
- [ ] Reopen the form after any SDK or backend change that affects data collection.

Official Google guidance:
- Google Mobile Ads SDK Data safety disclosure: https://developers.google.com/admob/android/privacy/play-data-disclosure
- Firebase Android SDK Data safety disclosure: https://firebase.google.com/docs/android/play-data-disclosure
- Data safety form: https://support.google.com/googleplay/android-developer/answer/10787469
- User Data policy and account deletion: https://support.google.com/googleplay/android-developer/answer/10144311


## Child Safety Standards website addition (2026-12-08)

The new public Child Safety Standards page is hosted in the separate `NIARIM-web` repository. It is a static public policy page and adds no Android SDK, Android permission, app-side data collection, backend field, or account-data retention behavior. Its public email and contact-form links lead to the already documented support channels; do not treat the website addition alone as a new Android SDK data category. If the app's release build changes to embed the site in a controlled WebView or collect information through an in-app-controlled page, re-evaluate the Data safety form.

The website policy URL is https://niarim.miranima-studio.com/child-safety/ and is deployed on the production `niarim-web` Worker (version 2714, 100% traffic; deployment `d69b423c-d556-4166-b892-92d1a4440b39`). Browser Rendering confirmed localized titles, body copy, reporting guidance, support contact, and Terms/Privacy links in all seven languages. The default English route returned navigation status 200. The page itself does not host or accept suspected CSAM files and explicitly instructs reporters not to attach or forward such material.


## Child-safety report marker and priority email (2026-12-08)

The app asks a user reporting a child-safety concern to begin the report reason with the literal marker `[CSAE]`. The backend derives `category: "child_safety"` from that user-entered reason and stores the category on the existing report record. The reason and related report details were already described in the privacy policy and in the “Moderation and reports” row above; the derived category is an internal moderation label, not a new identifier, contact detail, device datum, or SDK collection.

The child-safety notification lane sends the same report reason and existing report metadata to the same NIARIM moderation mailbox through the existing Resend integration. It changes rate limiting and subject labeling only. It does not add a recipient, SDK, collection purpose, external data processor, or new retention store. The daily counters and per-target throttle use the existing moderation daily/notice records. The normal Data safety mapping for report content, account identifiers and moderation records therefore remains the applicable mapping; verify it against the live backend and actual Play Console form before submission.


## Resolved Android release runtime dependency inventory (2026-12-08)

A CI job resolved the Android `releaseRuntimeClasspath` from the current `dev_branch` using Flutter 3.47.2, Dart 3.13.2, Java 17 and Gradle 9.1.0. Evidence: GitHub Actions run [48038137504](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48038137504), artifact `niarim-release-sdk-inventory-48038137504`, for commit `25c78f8c74c02c1e668466172a9c8f577712dfb8`. The artifact contains the complete Flutter dependency graph and Gradle `:app:dependencies --configuration releaseRuntimeClasspath` output.

| Android runtime component | Resolved version | Resolution path / notes |
|---|---:|---|
| Google Mobile Ads SDK | `com.google.android.gms:play-services-ads 24.9.0` | Transitive from Flutter `google_mobile_ads 7.0.0`; includes Ads API 24.9.0, Ads Identifier 18.0.0 and App Set 16.0.1. |
| Firebase Cloud Messaging | `com.google.firebase:firebase-messaging 25.1.3` | Firebase BoM 34.19.0, from `firebase_messaging 16.7.1`. |
| Firebase Installations | `com.google.firebase:firebase-installations 19.1.2` | Transitive from FCM / Firebase Core; Firebase Installations interop 17.3.0. |
| Firebase Common | `com.google.firebase:firebase-common 22.2.1` | Firebase BoM 34.19.0. |
| Google Play Billing | `com.android.billingclient:billing 8.0.0` | Transitive from Flutter `in_app_purchase 3.3.0` / Android plugin `in_app_purchase_android 0.5.2`. |
| Google Play Services Auth | `com.google.android.gms:play-services-auth 21.6.0` | Transitive from Flutter `google_sign_in 7.2.0`; auth-api-phone 18.0.2 and auth-base 18.0.10 also appear. |
| Google Ads measurement APIs | `play-services-measurement-sdk-api 20.1.2`, `play-services-measurement-base 20.1.2` | Transitive under Mobile Ads. This is not the Firebase Analytics SDK. |
| Firebase Analytics / Crashlytics | Not present in resolved graph | No `firebase-analytics`, `firebase-crashlytics` or `firebase-perf` artifact was found in this runtime graph. |

**Important interpretation:** this is the resolved Gradle runtime dependency graph for the release configuration, not a built/signed AAB inspection and not proof that every transitive library actively transmits data in NIARIM's runtime. In particular, the appearance of Google Play Services Location 19.0.0 beneath the Billing dependency tree does not by itself establish that NIARIM or Billing collects precise location. Likewise, Ads measurement artifacts do not mean Firebase Analytics is integrated. Review each provider's current disclosure and actual SDK configuration; do not declare a data category solely because a library appears transitively.

The exact Flutter plugin versions remain those in the locked dependency graph above. The exact native versions now replace the earlier “confirm from Gradle” placeholders for this commit. Re-run the inventory after any dependency, Firebase BoM, Gradle plugin or Android build change, and inspect the final signed AAB / merged manifest before the Play Console declaration is submitted.


## Merged Android release manifest audit (2026-12-08)

A second CI inventory run successfully executed Gradle :app:processReleaseMainManifest and uploaded the merged release manifest without signing. Evidence: [GitHub Actions run 48039276384](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48039276384), artifact niarim-release-sdk-inventory-48039276384, commit 528b892c1612b15b87589596f3c7deeef0d7a162. The file is niarim-release-merged-manifest.xml in that artifact.

### Verified merged manifest facts

- Package com.niarim.niarim; minSdkVersion=24; targetSdkVersion=36.
- Declared permissions: INTERNET, POST_NOTIFICATIONS, WAKE_LOCK, ACCESS_NETWORK_STATE, com.google.android.c2dm.permission.RECEIVE, com.android.vending.BILLING, com.google.android.gms.permission.AD_ID, ACCESS_ADSERVICES_AD_ID, ACCESS_ADSERVICES_ATTRIBUTION, ACCESS_ADSERVICES_TOPICS, FOREGROUND_SERVICE, USE_BIOMETRIC, USE_FINGERPRINT, and the app-signature-protected dynamic-receiver permission. These are manifest declarations, not proof that every permission is exercised or that a particular data category is collected.
- Advertising ID is not suppressed in the merged manifest. It explicitly contains com.google.android.gms.permission.AD_ID and the three Android AdServices permissions. Do not claim that NIARIM disables Advertising ID collection. The Google Mobile Ads SDK's current Data Safety disclosure must be reflected in the Play Console declaration, including device/account identifiers and the other SDK-collected categories described above. Re-check the exact SDK settings and provider disclosure at submission time.
- FCM metadata is present with firebase_messaging_auto_init_enabled=false; Firebase Analytics collection metadata is present with firebase_analytics_collection_enabled=false. This confirms the merged manifest defaults, not that no Firebase Installations/FID or SDK metadata is ever created by other initialization paths. The app's opt-in code explicitly calls setAutoInitEnabled(true) only after sign-in, notification preference and permission checks, and disables/deletes the token when opting out or signing out; confirm runtime behavior on a release device.
- INTERNET and POST_NOTIFICATIONS are present. There is no ACCESS_FINE_LOCATION or ACCESS_COARSE_LOCATION permission in this merged manifest. The transitive Play Services Location library noted in the dependency graph must not be misrepresented as precise-location permission or collection.
- MainActivity is exported for the launcher and two intentional .niashare file-open intent filters. It has no browsable web deep-link filter. The app's own Firebase messaging service and widget receivers are non-exported. Firebase's messaging receiver is exported but permission-protected by com.google.android.c2dm.permission.SEND; the Firebase Instance ID receiver has the same protection. Other exported framework components are permission-protected: Google Sign-In revocation service, Glance RemoteViews service (BIND_REMOTEVIEWS), WorkManager job service (BIND_JOB_SERVICE), and WorkManager diagnostics receiver (DUMP). Remaining listed activities/providers/receivers/services are non-exported or have no exported attribute (effective default depends on target SDK; review merged XML and platform rules).
- AdMob initialization provider and AdActivity are present as expected from Mobile Ads. This is another reason to use the SDK disclosure rather than treating the manifest as evidence of no advertising data flow.
- allowBackup=false and usesCleartextTraffic=false are present; network security config is attached.

### Data Safety consequence

The previous source-manifest statements about FCM opt-in and Firebase Analytics remain accurate as configuration facts. However, the merged release manifest confirms the Advertising ID permission is included. The Data Safety worksheet must explicitly account for the Google Mobile Ads SDK's disclosure and must not say Advertising ID collection is disabled. The final declaration still requires review of Google's current SDK disclosure, actual runtime behavior, the backend payload/retention map, and the final signed AAB; this unsigned manifest task is not an AAB audit or a completed Play Console declaration.


## Automated merged-manifest guard (2026-12-08)

The release inventory workflow now runs scripts/verify_google_play_merged_manifest.py against the generated merged release manifest. It fails closed if target SDK/min SDK floors, required privacy metadata, expected Mobile Ads permission declarations, backup/cleartext settings, location permissions, BROWSABLE intent filters, or the reviewed exported-component allowlist change unexpectedly. The guard passed in [run 48041550979](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48041550979), commit 7862bf4b6ccd857aea00fa6fa7e75c1930f86157. Its output confirms targetSdkVersion >= 36, intentional AD_ID presence, FCM auto-init and Firebase Analytics collection disabled, no coarse/fine location permission or BROWSABLE web deep-link filter, and eight explicitly reviewed exported components.

The complete exported allowlist includes MainActivity (launcher and .niashare file import; no permission), FlutterFirebaseMessagingReceiver and FirebaseInstanceIdReceiver (both protected by com.google.android.c2dm.permission.SEND), Google Sign-In RevocationBoundService (protected by its revocation notification permission), GlanceRemoteViewsService (BIND_REMOTEVIEWS), WorkManager SystemJobService (BIND_JOB_SERVICE), WorkManager DiagnosticsReceiver (DUMP), and androidx.profileinstaller.ProfileInstallReceiver (DUMP). The profile installer receiver is an additional exported framework component that is permission-protected; it is not an app-owned public entry point.

The guard's first attempt in run 48040947071 correctly failed because its expected Google Sign-In service class name was mistakenly written with an .internal package segment. The merged manifest showed the actual class as com.google.android.gms.auth.api.signin.RevocationBoundService; the allowlist was corrected and the next run passed. This was a test-allowlist mismatch, not a change to the app manifest or an exposed unprotected component.

The resolved runtime dependency graph still reports Google Mobile Ads 24.9.0. Google's currently published Android Mobile Ads Data safety page describes its latest SDK version 25.5.0 and the automatic collection/sharing categories already listed above. Treat that page as the provider's current disclosure guidance, not as proof that NIARIM embeds 25.5.0; verify the release AAB's resolved version and any version-specific disclosure before final Play Console attestation.


## Advertising ID: permission is present, but collection is optional (2026-12-08)

Important distinction: **the presence of `com.google.android.gms.permission.AD_ID` in the merged manifest does not mean Google Play requires NIARIM to collect the Advertising ID.** Google's official Mobile Ads SDK Data safety disclosure explicitly says Android Advertising ID collection is optional and developers can prevent it by updating the app manifest. Google's Android API documentation also documents removing a permission merged from a library by declaring it with `tools:node="remove"`.

Current NIARIM release baseline:

- The merged release manifest currently includes `com.google.android.gms.permission.AD_ID` and Android AdServices AD_ID / ATTRIBUTION / TOPICS permissions. This is the current AdMob-enabled configuration, not a Play policy requirement to collect the ID.
- `AdMobProvider` uses the standard Google Mobile Ads SDK and ordinary `AdRequest()` requests. `AdvertisingService` gates SDK initialization and requests on UMP `canRequestAds()`, but this consent gate is not equivalent to a global opt-out of Advertising ID collection for every user/region.
- If NIARIM retains the current AdMob default, conservatively include Advertising ID under Device or other IDs and the applicable advertising purpose in the Play Data safety form, subject to the exact SDK version's current disclosure and runtime verification.
- If NIARIM decides not to collect Advertising IDs, remove the permission from the final merged manifest (and review related AdServices permissions / SDK behavior), verify the resulting AAB, and update the Data safety declaration. Other Google Mobile Ads data categories such as IP address, app interactions and diagnostics may still be collected/shared; removing AD_ID does not make the AdMob SDK data-free.

No permission has been removed in this commit. This is a product/privacy choice because it affects ad measurement, personalization and monetization behavior; it should not be changed silently as a scanner fix. Google states that ID collection is optional, and its docs provide the manifest opt-out mechanism.

Official sources:
- Google Mobile Ads SDK Data safety disclosure: https://developers.google.com/admob/android/privacy/play-data-disclosure?hl=en
- Google AdvertisingIdClient API (including `tools:node="remove"` example): https://developers.google.com/android/reference/com/google/android/gms/ads/identifier/AdvertisingIdClient.Info
- Android 13 behavior changes / AD_ID permission: https://developer.android.com/about/versions/13/behavior-changes-13?hl=ja


### NIARIM policy and source cross-check for AdMob

The production website privacy policy (`NIARIM-web/public/privacy/index.html` and `public/js/i18n-dict-legal.js`) discloses the Google AdMob SDK's advertising identifier, App Set ID, IP address, app interactions, diagnostics, third-party sharing and TLS encryption. The same SDK disclosure appears in all seven supported website locales (ja, en, zh, zh-Hant, ko, fr, es). The in-app privacy-policy screen renders the matching localized Article 3 text and links to the public policy. The in-app privacy options button is shown when UMP returns `PrivacyOptionsRequirementStatus.required`, and it opens the UMP privacy options form.

A repository search found no direct NIARIM call to `AdvertisingIdClient.getAdvertisingIdInfo()` or `AdvertisingIdClient` APIs. This does **not** establish that the ID is not collected: the Google Mobile Ads SDK can collect it automatically. The code uses `MobileAds.instance.initialize()` and ordinary `AdRequest()` requests after the UMP `canRequestAds()` gate.


The in-app privacy policy's Article 3 was also checked directly in all seven Flutter ARB locale files (`app_en.arb`, `app_es.arb`, `app_fr.arb`, `app_ja.arb`, `app_ko.arb`, `app_zh.arb`, `app_zh_Hant.arb`). Every locale contains the AdMob disclosure and Advertising ID reference. This aligns the in-app text with the seven production website privacy routes verified on 2026-12-08.


## Current-head AAB embedded-manifest evidence (2026-12-08)

The latest signed AAB from run 48057495951 was downloaded and checksum-verified. Bundletool 1.18.3 validated the AAB and dumped its actual base-module manifest; that embedded manifest passed scripts/verify_google_play_merged_manifest.py and a separate package/version check. It reports package com.niarim.niarim, versionName 1.0.0, versionCode 6, minSdk 24 and targetSdk 36. It retains AD_ID and AdServices permissions, sets FCM auto-init and Firebase Analytics collection to false, has no coarse/fine location permission or BROWSABLE deep-link, and passes the reviewed exported-component allowlist plus backup/cleartext checks. This closes the earlier gap between the Gradle intermediate merged manifest and the manifest actually embedded in the AAB.

The AAB is signed with the configured NIARIM upload key (CI fingerprint comparison and local jarsigner verification passed). AAB SHA-256: ddb845ee68c4613fd6d1d7b8b0e3a883ddd1bb3b4b2a6e0d5482ddb7b0198aaf. This verifies the upload-key candidate, not the Play App Signing certificate or live runtime traffic.

## Latest source-head dependency and merged-manifest confirmation (2026-12-09)

To remove the earlier 2026-12-08 inventory checkpoint as the only evidence, the compliance workflow re-resolved Flutter dependencies, Android releaseRuntimeClasspath, and the release merged manifest against dev_branch commit 7f653aea9a6b564eeaa58c8143d9ecd9f2918e8b. Both jobs in [GitHub Actions run 48199430249](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48199430249) completed successfully. Artifact: niarim-release-sdk-inventory-48199430249.

The refreshed releaseRuntimeClasspath confirms the same native versions recorded above:

| Android runtime component | Latest resolved version |
|---|---:|
| Google Mobile Ads | com.google.android.gms:play-services-ads 24.9.0 (Ads API 24.9.0; Ads Identifier 18.0.0; App Set 16.0.1) |
| Firebase Cloud Messaging | com.google.firebase:firebase-messaging 25.1.3 |
| Firebase Installations | com.google.firebase:firebase-installations 19.1.2 |
| Firebase Common | com.google.firebase:firebase-common 22.2.1 |
| Google Play Billing | com.android.billingclient:billing 8.0.0 |
| Google Sign-In | com.google.android.gms:play-services-auth 21.6.0 |
| Google Ads measurement | play-services-measurement-sdk-api / play-services-measurement-base 20.1.2 |

The same dependency report contains play-services-location 19.0.0 transitively under the Mobile Ads/Billing dependency graph. Its presence is not evidence that NIARIM requests or collects precise location. No firebase-analytics, firebase-crashlytics or firebase-perf artifact is present in the resolved release runtime graph.

The current merged release manifest passed scripts/verify_google_play_merged_manifest.py and confirms package com.niarim.niarim, minSdk 24, targetSdk 36, AD_ID and Android AdServices ID / attribution / topics permissions, FCM auto-init disabled by default, Firebase Analytics collection disabled, no ACCESS_COARSE_LOCATION or ACCESS_FINE_LOCATION permission, allowBackup=false, and usesCleartextTraffic=false. The merged-manifest guard also passed its reviewed exported-component allowlist.

Interpretation for the Play Console: do not state that Advertising ID is disabled or absent. Reconcile the AD_ID declaration and the Mobile Ads SDK's automatically collected/shared categories with the live Data safety form. UMP consent is not, by itself, proof that every SDK collection stops. The manifest permission is evidence of the release configuration, not proof that every possible data flow occurs in every session.

The signed AAB 1.0.0 (7) was built from app-source commit 686c30347645a11df6dac21cc145deb8afac30a5. Subsequent commits changed production app code in the community detail / PC portrait viewer, work description and comments widgets, and sign-in banner state; see docs/google-play-submission-readiness.md under “Release AAB freshness correction — 2026-12-09”. Therefore build 7 is a verified historical candidate and must not be submitted as the current app-source build. These later changes did not modify pubspec.yaml, pubspec.lock, Android permissions or the release build configuration. The 2026-12-09 compliance inventory run 48232770922 is resolving the release dependency graph and merged manifest on the newer source checkpoint; its completed artifact, followed by the queued post-workflow-fix run, is the source-of-truth for final SDK versions. A new signed AAB must be built from the final tested dev_branch HEAD after the eight-shard Flutter suite passes.

This latest CI confirmation does not complete the Play Console Data safety form, prove runtime network behavior, or replace signed-device tests. The form must be completed and saved in Play Console using the current provider disclosures and actual app/backend flows.

## Latest source-head SDK inventory and merged-manifest recheck (2026-12-09)

GitHub Actions [run 48232770922](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48232770922) completed successfully on source checkpoint `391f9ae0bb9d789fa186482e3b9626953855aea7`. Both the static Play preflight and the Android release SDK inventory / merged-manifest guard passed. Artifacts: `google-play-compliance-48232770922` (ID `16251360252`) and `niarim-release-sdk-inventory-48232770922` (ID `16250638866`).

The resolved Android release runtime graph confirms:

| Android runtime component | Resolved version |
|---|---:|
| Google Mobile Ads | `com.google.android.gms:play-services-ads 24.9.0` |
| Ads Identifier | `play-services-ads-identifier 18.0.0` |
| App Set | `play-services-appset 16.0.1` |
| Firebase Cloud Messaging | `firebase-messaging 25.1.3` |
| Firebase Installations | `firebase-installations 19.1.2` |
| Google Play Billing | `com.android.billingclient:billing 8.0.0` |
| Google Sign-In | `play-services-auth 21.6.0` |
| Google measurement | `play-services-measurement-sdk-api / base 20.1.2` |

The refreshed release merged manifest reports package `com.niarim.niarim`, minSdk 24 and targetSdk 36; `AD_ID` and Android AdServices ID / attribution / topics permissions are present; coarse/fine location permissions are absent; `allowBackup=false`, `usesCleartextTraffic=false`, FCM auto-init=false and Firebase Analytics collection=false. The exported-component / privacy guard passed.

**Manifest-version caveat:** this inventory workflow invokes Gradle's manifest task without the Flutter build invocation that injects the pubspec version, so this unsigned intermediate manifest displays Gradle defaults (`versionCode=1`, `versionName=1.0`). It is used here only to inspect dependency resolution, privacy declarations and exported components. It is not a release artifact and must not be used to infer the version of the signed AAB. The signed AAB build 7 manifest was separately verified as `1.0.0 (7)` in run 48185380129.

The later app-source UI changes do not modify `pubspec.yaml`, `pubspec.lock`, Android permissions or Gradle release configuration, so this dependency inventory remains the appropriate SDK baseline for the current app source. A post-concurrency-fix compliance run is queued on the newer documentation/workflow checkpoint and will re-resolve the same inputs. This inventory does not complete the Play Console Data safety / Advertising ID form or any of the seven manual attestations.

## Latest branch-head SDK / Manifest check — 2026-12-09

The latest Android release inventory completed in [Google Play compliance run 48232964461](https://github.com/sakurasemaika-creator/NIARIM/actions/runs/48232964461) on `dev_branch` commit `07231e3406497d56741f7c55fa64b01d45bcd0a5`. Artifact `niarim-release-sdk-inventory-48232964461` (ID `16250044843`) was downloaded and inspected.

The resolved Android `releaseRuntimeClasspath` confirms the following versions on the current branch:

| Android runtime component | Resolved version |
|---|---:|
| Google Mobile Ads | `com.google.android.gms:play-services-ads 24.9.0` |
| Firebase Cloud Messaging | `com.google.firebase:firebase-messaging 25.1.3` |
| Firebase Installations | `com.google.firebase:firebase-installations 19.1.2` |
| Firebase Common | `com.google.firebase:firebase-common 22.2.1` |
| Google Play Billing | `com.android.billingclient:billing 8.0.0` |
| Google Sign-In | `com.google.android.gms:play-services-auth 21.6.0` |
| Google Ads measurement | `play-services-measurement-sdk-api` / `play-services-measurement-base 20.1.2` |

The release dependency graph contains `play-services-location 19.0.0` transitively below the Billing dependency tree; this alone is not evidence that NIARIM requests or collects precise location. Firebase Analytics, Crashlytics and Performance Monitoring are absent from the resolved runtime dependency graph.

The merged release Manifest guard passed on the same run: package `com.niarim.niarim`, targetSdk 36, `AD_ID` and Android AdServices ID / attribution / topics permissions present, FCM auto-init disabled by default, Firebase Analytics collection disabled, no coarse/fine location permission, `allowBackup=false`, `usesCleartextTraffic=false`, and reviewed exported-component allowlist passed. The manifest is an unsigned Gradle intermediate inventory output and is not a signed AAB; its default version fields must not be used as the actual app version.

**Play Console consequence:** the AD_ID / AdServices permissions remain present. The app should not declare Advertising ID absent or disabled. Complete the Advertising ID declaration and Data safety answers against the Mobile Ads SDK's disclosed data categories and NIARIM's backend flows. UMP consent gating does not prove all SDK collection is disabled. This source inventory still does not inspect live Play Console forms or runtime network traffic.

The signed build 1.0.0 (7) remains a historical bundle from app-source commit `686c30347645a11df6dac21cc145deb8afac30a5`; later community UI app-source changes mean it must not be uploaded as the final current-source candidate. The latest inventory does not build or sign an AAB. Build a new versionCode 8+ AAB only after the full Flutter suite passes on the final app-source checkpoint.