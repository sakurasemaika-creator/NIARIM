#!/usr/bin/env python3
"""NIARIM-specific static preflight checks for Google Play submissions."""

from __future__ import annotations

import argparse
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ANDROID_NS = "{http://schemas.android.com/apk/res/android}"
EXPECTED_PACKAGE = "com.niarim.niarim"
PRIVACY_URL = "https://niarim.miranima-studio.com/privacy/"
ACCOUNT_DELETION_PATH = "/account-deletion/"


def check(results: list[tuple[str, bool, str]], label: str, ok: bool, detail: str) -> None:
    results.append((label, ok, detail))


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path("."))
    args = parser.parse_args()
    root = args.root.resolve()

    results: list[tuple[str, bool, str]] = []
    gradle_path = root / "android/app/build.gradle.kts"
    manifest_path = root / "android/app/src/main/AndroidManifest.xml"
    strings_path = root / "android/app/src/main/res/values/app_strings.xml"
    pubspec_path = root / "pubspec.yaml"
    privacy_screen_path = root / "lib/screens/settings/privacy_policy_screen.dart"
    settings_screen_path = root / "lib/screens/settings/settings_screen.dart"
    ads_path = root / "lib/services/advertising_service.dart"
    deletion_route_path = root / "backend/src/api/routes/accountDeletion.ts"

    def read(path: Path) -> str:
        return path.read_text(encoding="utf-8")

    try:
        gradle = read(gradle_path)
        target_ok = bool(re.search(
            r"targetSdk\s*=\s*maxOf\s*\(\s*flutter\.targetSdkVersion\s*,\s*36\s*\)",
            gradle,
        ))
        check(results, "Android target API floor", target_ok,
              "targetSdk is explicitly floored at API 36" if target_ok else
              "Set targetSdk = maxOf(flutter.targetSdkVersion, 36)")

        manifest = ET.parse(manifest_path).getroot()
        metadata = manifest.find(f"./application/meta-data[@{ANDROID_NS}name='com.niarim.PRIVACY_POLICY_URL']")
        metadata_ok = metadata is not None and metadata.get(ANDROID_NS + "value") == "@string/privacy_policy_url"
        check(results, "Manifest privacy-policy metadata", metadata_ok,
              "Canonical privacy-policy metadata is present" if metadata_ok else
              "Add com.niarim.PRIVACY_POLICY_URL metadata to the main manifest")

        fcm_auto_init = manifest.find(f"./application/meta-data[@{ANDROID_NS}name='firebase_messaging_auto_init_enabled']")
        fcm_default_off = fcm_auto_init is not None and fcm_auto_init.get(ANDROID_NS + "value", "").lower() == "false"
        check(results, "FCM auto-init defaults to off", fcm_default_off,
              "FCM cannot create a token before explicit signed-in opt-in" if fcm_default_off else
              "Set firebase_messaging_auto_init_enabled=false in the main application manifest")

        analytics_auto_collection = manifest.find(f"./application/meta-data[@{ANDROID_NS}name='firebase_analytics_collection_enabled']")
        analytics_default_off = analytics_auto_collection is not None and analytics_auto_collection.get(ANDROID_NS + "value", "").lower() == "false"
        check(results, "Firebase Analytics auto-collection defaults to off", analytics_default_off,
              "Firebase Analytics auto-collection is explicitly disabled" if analytics_default_off else
              "Set firebase_analytics_collection_enabled=false in the main application manifest")

        resources = ET.parse(strings_path).getroot()
        url_node = resources.find("./string[@name='privacy_policy_url']")
        url_ok = url_node is not None and (url_node.text or "").strip() == PRIVACY_URL
        check(results, "Canonical privacy-policy URL", url_ok,
              PRIVACY_URL if url_ok else "Set @string/privacy_policy_url to the official HTTPS policy URL")

        application_id_ok = 'applicationId = "com.niarim.niarim"' in gradle
        check(results, "Android application ID", application_id_ok,
              EXPECTED_PACKAGE if application_id_ok else "Confirm the Play application ID")

        pubspec = read(pubspec_path)
        ads_dependency = bool(re.search(r"^\s*google_mobile_ads:", pubspec, re.M))
        billing_dependency = bool(re.search(r"^\s*in_app_purchase:", pubspec, re.M))
        check(results, "Google Mobile Ads dependency", ads_dependency,
              "google_mobile_ads is declared" if ads_dependency else "Google Mobile Ads dependency is missing")
        check(results, "Google Play Billing dependency", billing_dependency,
              "in_app_purchase is declared" if billing_dependency else "in_app_purchase dependency is missing")

        privacy_screen = read(privacy_screen_path)
        link_ok = (
            "privacyPolicyOnlineLink" in privacy_screen
            and "niarim.miranima-studio.com" in privacy_screen
            and "LaunchMode.externalApplication" in privacy_screen
        )
        check(results, "In-app online privacy-policy link", link_ok,
              "In-app policy screen links to the public policy page" if link_ok else
              "Add an external-browser link to the public privacy policy in the in-app policy screen")

        locale_files = ("ja", "en", "es", "fr", "ko", "zh", "zh_Hant")
        translations_ok = True
        for lang in locale_files:
            arb_path = root / f"lib/l10n/app_{lang}.arb"
            try:
                arb = json.loads(read(arb_path))
                ok = isinstance(arb.get("privacyPolicyOnlineLink"), str) and bool(arb["privacyPolicyOnlineLink"].strip())
            except (OSError, json.JSONDecodeError):
                ok = False
            check(results, f"Privacy link translation ({lang})", ok,
                  "Translation key is present" if ok else f"Add a valid privacyPolicyOnlineLink to app_{lang}.arb")
            translations_ok = translations_ok and ok
        check(results, "All supported privacy-link translations", translations_ok,
              "All seven supported locales have the link label" if translations_ok else
              "One or more locale files are missing or invalid")

        settings_screen = read(settings_screen_path)
        deletion_link_ok = ACCOUNT_DELETION_PATH in settings_screen and "settingsAccountDeletionTitle" in settings_screen
        check(results, "In-app account-deletion entry point", deletion_link_ok,
              "Settings exposes the external account-deletion page" if deletion_link_ok else
              "Add an account-deletion entry point to Settings")

        check(results, "Account-deletion backend route", deletion_route_path.is_file(),
              "Account-deletion API route source is present" if deletion_route_path.is_file() else
              "Account-deletion API route source is missing")

        push_service_path = root / "lib/services/push_notification_service.dart"
        push_service = read(push_service_path)
        signed_out_branch = re.search(
            r"if \(owner == null \|\| account == null \|\| api == null\) \{(.*?)\n    \}",
            push_service,
            re.S,
        )
        signed_out_auto_init_off = (
            signed_out_branch is not None
            and "await _setAutoInit(false)" in signed_out_branch.group(1)
            and "_messaging.deleteToken()" in signed_out_branch.group(1)
        )
        check(results, "FCM auto-init stops after sign-out", signed_out_auto_init_off,
              "Signed-out sessions disable auto-init and invalidate the token" if signed_out_auto_init_off else
              "Disable FCM auto-init and delete the token when no account is signed in")

        ads = read(ads_path)
        ump_ok = (
            "requestConsentInfoUpdate" in ads
            and "canRequestAds()" in ads
            and "_provider.initialize()" in ads
        )
        check(results, "UMP consent gate before AdMob initialization", ump_ok,
              "UMP consent status gates AdMob initialization and ad requests" if ump_ok else
              "Review UMP consent flow before initializing/requesting ads")


        # Source-level evidence for heuristic scanner findings. These checks do
        # not replace Play Console declarations or release-device verification.
        font_catalog_path = root / "assets/font_catalog/font_catalog.json"
        font_catalog = json.loads(read(font_catalog_path))
        font_entries_ok = (
            isinstance(font_catalog, list)
            and len(font_catalog) > 0
            and all(
                isinstance(item, dict)
                and isinstance(item.get("id"), str) and item["id"].strip()
                and isinstance(item.get("displayName"), str) and item["displayName"].strip()
                and isinstance(item.get("fileName"), str) and item["fileName"].strip()
                and isinstance(item.get("sourceUrl"), str)
                and item["sourceUrl"].startswith(("https://raw.githubusercontent.com/google/fonts/", "https://raw.githubusercontent.com/notofonts/noto-cjk/"))
                and isinstance(item.get("license"), str) and item["license"].strip()
                and isinstance(item.get("sizeBytes"), int) and item["sizeBytes"] > 0
                for item in font_catalog
            )
            and len({item["id"] for item in font_catalog}) == len(font_catalog)
        )
        check(results, "Google Fonts catalogue contains real licensed font entries",
              font_entries_ok,
              f"{len(font_catalog)} unique Google Fonts entries have source URLs, licences and sizes"
              if font_entries_ok else
              "Remove invalid/placeholder entries and verify every catalogue source and licence")

        premium_screen = read(root / "lib/screens/premium/premium_screen.dart")
        self_service_cancel_ok = all(token in premium_screen for token in (
            "premiumCancelSubscriptionButton",
            "premiumManageSubscriptionButton",
            "premium.cancelPlaySubscription()",
            "play.google.com",
            "_confirmCancelSubscription",
        ))
        check(results, "Premium has in-app cancellation and Play subscription management",
              self_service_cancel_ok,
              "An active subscriber can initiate cancellation in-app and open Google Play subscription management"
              if self_service_cancel_ok else
              "Provide a discoverable self-service cancellation path and Play subscription-management link")

        google_auth = read(root / "lib/services/google_auth_service.dart")
        # Since 2026-12-08 the auth service intentionally persists a NIARIM
        # login session (last account identity + backend-issued session
        # token) so login survives restarts. The boundary to guard is that
        # this credential lives only in platform secure storage, never in
        # plain SharedPreferences, and that the stored record carries the
        # NIARIM session token rather than a Google OAuth token.
        session_in_secure_storage = (
            "FlutterSecureStorage" in google_auth
            and "SharedPreferences" not in google_auth
            and "'sessionToken': sessionToken" in google_auth
            and "'idToken'" not in google_auth
        )
        check(results, "Login session token is kept only in platform-protected storage",
              session_in_secure_storage,
              "NIARIM session identity/token persist only via flutter_secure_storage; no SharedPreferences credential write and no persisted Google ID token"
              if session_in_secure_storage else
              "Review session persistence: credentials must stay in platform secure storage, never plain SharedPreferences")

        activity = manifest.find(
            f"./application/activity[@{ANDROID_NS}name='.MainActivity']"
        )
        activity_filters = [] if activity is None else activity.findall("intent-filter")
        browsable_filters = any(
            any(
                category.get(ANDROID_NS + "name") == "android.intent.category.BROWSABLE"
                for category in intent_filter.findall("category")
            )
            for intent_filter in activity_filters
        )
        declared_schemes = {
            data.get(ANDROID_NS + "scheme")
            for intent_filter in activity_filters
            for data in intent_filter.findall("data")
            if data.get(ANDROID_NS + "scheme")
        }
        file_import_only = (
            activity is not None
            and not browsable_filters
            and declared_schemes.issubset({"content"})
        )
        check(results, "Exported activity has no custom browsable web deep-link scheme",
              file_import_only,
              "Export is for launcher/file import; URI filters are content:// only and not BROWSABLE"
              if file_import_only else
              "Review exported intent filters and configure verified Android App Links for web URLs")

        notices_native = read(
            root / "android/app/src/main/kotlin/com/niarim/niarim/CommunityNotices.kt"
        )
        activity_native = read(
            root / "android/app/src/main/kotlin/com/niarim/niarim/MainActivity.kt"
        )
        permission_guard_ok = (
            "checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)" in notices_native
            and "PackageManager.PERMISSION_GRANTED" in notices_native
            and "areNotificationsEnabled()" in notices_native
            and "requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS)" in activity_native
        )
        check(results, "Notification permission is checked and requested at runtime",
              permission_guard_ok,
              "Native display checks permission and the activity requests it only for a pending notification"
              if permission_guard_ok else
              "Add runtime permission checks, request flow and graceful denial handling")

        modal_observer = read(root / "lib/services/ad_modal_visibility_observer.dart")
        modal_is_observer_only = (
            "class AdModalVisibilityObserver extends NavigatorObserver" in modal_observer
            and "Widget build(" not in modal_observer
            and "GestureDetector(" not in modal_observer
            and "InkWell(" not in modal_observer
            and "IconButton(" not in modal_observer
        )
        check(results, "Ad modal visibility observer defines no interactive touch targets",
              modal_is_observer_only,
              "The flagged file is a NavigatorObserver and contains no controls or fixed-size hit targets"
              if modal_is_observer_only else
              "Review interactive controls and ensure touch targets meet Android accessibility guidance")

    except (OSError, ET.ParseError) as exc:
        print(f"ERROR: Could not inspect required project files: {exc}", file=sys.stderr)
        return 2

    failures = 0
    for label, ok, detail in results:
        status = "PASS" if ok else "FAIL"
        print(f"[{status}] {label}: {detail}")
        if not ok:
            failures += 1

    print(f"\nNIARIM release basics: {len(results) - failures}/{len(results)} passed; {failures} failed.")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
