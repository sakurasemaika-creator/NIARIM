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
