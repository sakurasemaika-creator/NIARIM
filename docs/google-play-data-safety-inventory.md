# NIARIM Google Play Data safety inventory (preparation worksheet)

Reviewed against the repository privacy policy and current Android/Flutter integrations: 2026-12-07.

**Do not paste this worksheet as a completed Data safety declaration.** Google defines collection to include information sent off-device by app libraries/SDKs, even when it goes directly to a third party. Sharing has its own definition and exceptions. The developer must make the final declarations in Play Console and keep them consistent with actual runtime behavior and SDK versions.

## App/backend data described by NIARIM's privacy policy

| Data / activity | Source and purpose described in NIARIM | Play Console review |
|---|---|---|
| Google account identifier, NIARIM User ID, email address | Google Sign-In is used for Work Plaza, Opals and Premium purchase verification. The backend uses identity data to authenticate and associate the NIARIM ID; email is retained for moderation notices. | Review under Personal info (email address and any account identifier that meets Google's definitions). Check optional/required and deletion behavior. |
| User-generated work metadata | Work Plaza stores YouTube video ID, title, statistics, publication date, tags and channel name/icon URL to show published works. | Review App activity and any other data types that apply to uploaded metadata. Actual drawing/project files are local unless a user explicitly exports/shares/uploads them. |
| Community interactions | Reports, blocks, follows, bookmarks, reposts, tags, moderation status and related counts are stored for Work Plaza functions and safety. | Review the appropriate App activity / Other info data types and purposes based on the current form definitions. |
| Notification identifier | Firebase Cloud Messaging issues a device token only when Work Plaza notifications are enabled; the backend stores it to address notifications. | Review Device or other IDs and whether this is optional based on the actual opt-in flow. |
| Purchase/subscription metadata | Backend stores product ID, SHA-256 hash of the Google Play purchase token, verification outcome and expiry; no card number is collected by NIARIM. | Review Purchase history / Financial info definitions. Do not declare payment-card details as collected by NIARIM unless the runtime actually receives them. |
| Opal balances and history | Wallet balance, coin history, bonus/mission claims, gifts and redemption history are stored for the in-app rewards system. | Review Financial info or Other info definitions and the exact purposes available in the current form. |
| Rewarded-ad verification | AdMob server-side receipt transaction ID, reward amount and time are retained to prevent duplicate grants; a country code derived from IP is stored for the country-rate decision, not the IP itself. | Review App activity, Device or other IDs, and Approximate location where the live implementation and Google's definitions require it. |
| Moderation and reports | Report details, enforcement records and delivery of moderation notices are stored to operate and secure the community. | Review Personal info / App activity / Other info, depending on the actual fields. |
| Website inquiries | The official website form and direct support email send name, email, inquiry type/content, received timestamp and attachment metadata to NIARIM's Tokyo-region server for one year; attachment contents are not stored. | Determine whether the Play Data safety form applies to any in-app initiated web flow; do not assume website-only collection is part of Android app collection. |

## Third-party SDKs and APIs requiring their own current SDK review

| SDK / service | Source evidence | Confirm in the SDK's current disclosure |
|---|---|---|
| Google Mobile Ads / AdMob | google_mobile_ads, UMP consent gate, rewarded ads, banner ads | Advertising ID and other device/diagnostic data, purposes, personalization/consent choices, sharing, retention and deletion options. |
| Google Sign-In | google_sign_in | Identity/account data the SDK transmits, and the relationship between the Google identity and NIARIM's backend records. |
| Firebase Cloud Messaging | firebase_messaging | Device token, delivery metadata and any diagnostic data sent by the SDK. |
| Google Play Billing | in_app_purchase | Purchase and subscription information transmitted through Google Play; distinguish payment data held by Google from purchase tokens and entitlement data held by NIARIM. |
| YouTube Data API | Explicit upload and video-management flows | User-initiated video upload, channel metadata, permissions/scopes and data exchanged with Google/YouTube. |
| GitHub font download | Manual font download from Settings | IP address and requested font file metadata at download time. This is user-initiated; no artwork is sent. |

## Local-only data to distinguish from off-device collection

NIARIM's drawing projects, frame data, local fonts/materials/brushes and ordinary editor settings are intended to remain on the device. Confirm no backup, crash, analytics, cloud-sync or telemetry path sends these data off-device in the release build. Do not mark locally stored data as collected merely because it exists on the device; Google's definition focuses on transmission off-device.

## Before completing the Play Console form

- [ ] Inspect the exact dependency lockfile and release AAB SDK inventory; review each third-party SDK's latest Data safety guidance.
- [ ] Verify the actual backend payloads and AWS records against Article 7 of the privacy policy.
- [ ] Check all user-initiated YouTube upload, external share, contact form and font download flows.
- [ ] Mark a data type optional only if every user can genuinely opt out or decline it without the primary functionality requiring it.
- [ ] Reconcile collection, sharing, purposes, retention, encryption in transit and deletion answers with the actual release build.
- [ ] Reopen the form after any SDK or backend change that affects data collection.

Official Google guidance:
- Data safety form: https://support.google.com/googleplay/android-developer/answer/10787469
- User Data policy and account deletion: https://support.google.com/googleplay/android-developer/answer/10144311
