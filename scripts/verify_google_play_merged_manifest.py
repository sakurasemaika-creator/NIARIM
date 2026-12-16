#!/usr/bin/env python3
"""Fail-closed privacy and exported-component checks for the merged Android release manifest."""

from __future__ import annotations

import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ANDROID = "{http://schemas.android.com/apk/res/android}"
EXPECTED_EXPORTED = {
    "com.niarim.niarim.MainActivity": None,
    "io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingReceiver":
        "com.google.android.c2dm.permission.SEND",
    "com.google.firebase.iid.FirebaseInstanceIdReceiver":
        "com.google.android.c2dm.permission.SEND",
    "com.google.android.gms.auth.api.signin.RevocationBoundService":
        "com.google.android.gms.auth.api.signin.permission.REVOCATION_NOTIFICATION",
    "androidx.glance.appwidget.GlanceRemoteViewsService":
        "android.permission.BIND_REMOTEVIEWS",
    "androidx.work.impl.background.systemjob.SystemJobService":
        "android.permission.BIND_JOB_SERVICE",
    "androidx.work.impl.diagnostics.DiagnosticsReceiver":
        "android.permission.DUMP",
    "androidx.profileinstaller.ProfileInstallReceiver":
        "android.permission.DUMP",
}


def fail(message: str) -> None:
    print(f"FAIL: {message}", file=sys.stderr)


def main() -> int:
    if len(sys.argv) != 2:
        print("Usage: verify_google_play_merged_manifest.py <merged-AndroidManifest.xml>")
        return 2

    manifest_path = Path(sys.argv[1])
    if not manifest_path.is_file():
        fail(f"manifest does not exist: {manifest_path}")
        return 1

    try:
        root = ET.parse(manifest_path).getroot()
    except (ET.ParseError, OSError) as exc:
        fail(f"cannot parse merged manifest: {exc}")
        return 1

    errors: list[str] = []
    if root.tag != "manifest":
        errors.append("root element is not <manifest>")

    uses_sdk = root.find("uses-sdk")
    if uses_sdk is None:
        errors.append("merged manifest has no <uses-sdk>")
    else:
        try:
            min_sdk = int(uses_sdk.get(ANDROID + "minSdkVersion", "0"))
            target_sdk = int(uses_sdk.get(ANDROID + "targetSdkVersion", "0"))
            if min_sdk < 24:
                errors.append(f"minSdkVersion unexpectedly below 24: {min_sdk}")
            if target_sdk < 36:
                errors.append(f"targetSdkVersion unexpectedly below 36: {target_sdk}")
        except ValueError:
            errors.append("minSdkVersion/targetSdkVersion is not numeric")

    permissions = {
        element.get(ANDROID + "name")
        for element in root.findall("uses-permission")
    }
    required_permissions = {
        "android.permission.INTERNET",
        "android.permission.POST_NOTIFICATIONS",
        "com.google.android.gms.permission.AD_ID",
        "android.permission.ACCESS_ADSERVICES_AD_ID",
        "android.permission.ACCESS_ADSERVICES_ATTRIBUTION",
        "android.permission.ACCESS_ADSERVICES_TOPICS",
    }
    for permission in sorted(required_permissions - permissions):
        errors.append(f"expected merged permission is missing: {permission}")

    # Permissions NIARIM never uses. A plugin/SDK update must not silently
    # add one to the merged manifest: location (above all), biometric
    # prompts (removed in the app manifest; session storage is Keystore
    # only), microphone/camera/contacts, and broad storage access
    # (imports go through the photo picker / SAF / MediaStore instead).
    forbidden_permissions = {
        "android.permission.ACCESS_FINE_LOCATION",
        "android.permission.ACCESS_COARSE_LOCATION",
        "android.permission.USE_BIOMETRIC",
        "android.permission.USE_FINGERPRINT",
        "android.permission.RECORD_AUDIO",
        "android.permission.CAMERA",
        "android.permission.READ_CONTACTS",
        "android.permission.READ_EXTERNAL_STORAGE",
        "android.permission.WRITE_EXTERNAL_STORAGE",
        "android.permission.MANAGE_EXTERNAL_STORAGE",
        "android.permission.READ_MEDIA_IMAGES",
        "android.permission.READ_MEDIA_VIDEO",
        "android.permission.READ_MEDIA_AUDIO",
        "android.permission.SYSTEM_ALERT_WINDOW",
        "android.permission.REQUEST_INSTALL_PACKAGES",
    }
    for permission in sorted(forbidden_permissions & permissions):
        errors.append(f"unexpected forbidden permission: {permission}")

    application = root.find("application")
    if application is None:
        errors.append("merged manifest has no <application>")
    else:
        if application.get(ANDROID + "allowBackup") != "false":
            errors.append("application allowBackup must remain false")
        if application.get(ANDROID + "usesCleartextTraffic") != "false":
            errors.append("application usesCleartextTraffic must remain false")
        if application.get(ANDROID + "networkSecurityConfig") is None:
            errors.append("application networkSecurityConfig must remain set")
        if application.get(ANDROID + "allowAudioPlaybackCapture") != "false":
            errors.append("application allowAudioPlaybackCapture must remain false")
        if application.get(ANDROID + "debuggable") == "true":
            errors.append("release application must not be debuggable")

        metadata = {
            item.get(ANDROID + "name"): item.get(ANDROID + "value")
            for item in application.findall("meta-data")
        }
        if metadata.get("firebase_messaging_auto_init_enabled") != "false":
            errors.append("FCM auto-init default must remain false")
        if metadata.get("firebase_analytics_collection_enabled") != "false":
            errors.append("Firebase Analytics collection must remain disabled")

        actual_exported: dict[str, str | None] = {}
        for tag in ("activity", "activity-alias", "service", "receiver", "provider"):
            for component in application.findall(tag):
                name = component.get(ANDROID + "name")
                exported = component.get(ANDROID + "exported")
                permission = component.get(ANDROID + "permission")
                filters = component.findall("intent-filter")
                if filters and exported is None:
                    errors.append(f"{tag} {name} has intent-filter but no explicit android:exported")
                if exported == "true":
                    if not name:
                        errors.append(f"exported {tag} has no android:name")
                    else:
                        actual_exported[name] = permission

                for intent_filter in filters:
                    categories = {
                        item.get(ANDROID + "name")
                        for item in intent_filter.findall("category")
                    }
                    if "android.intent.category.BROWSABLE" in categories:
                        errors.append(f"unexpected BROWSABLE intent filter on {name}")

        if actual_exported != EXPECTED_EXPORTED:
            missing = sorted(set(EXPECTED_EXPORTED) - set(actual_exported))
            unexpected = sorted(set(actual_exported) - set(EXPECTED_EXPORTED))
            changed = sorted(
                name for name in set(actual_exported) & set(EXPECTED_EXPORTED)
                if actual_exported[name] != EXPECTED_EXPORTED[name]
            )
            if missing:
                errors.append("expected exported components missing: " + ", ".join(missing))
            if unexpected:
                errors.append("unreviewed exported components added: " + ", ".join(unexpected))
            for name in changed:
                errors.append(
                    f"export permission changed for {name}: "
                    f"{actual_exported[name]!r} != {EXPECTED_EXPORTED[name]!r}"
                )

        main_activity = next(
            (item for item in application.findall("activity")
             if item.get(ANDROID + "name") == "com.niarim.niarim.MainActivity"),
            None,
        )
        if main_activity is None:
            errors.append("MainActivity is missing")
        else:
            filters = main_activity.findall("intent-filter")
            has_launcher = any(
                any(action.get(ANDROID + "name") == "android.intent.action.MAIN"
                    for action in f.findall("action"))
                and any(category.get(ANDROID + "name") == "android.intent.category.LAUNCHER"
                        for category in f.findall("category"))
                for f in filters
            )
            has_niashare_mime = any(
                any(action.get(ANDROID + "name") == "android.intent.action.VIEW"
                    for action in f.findall("action"))
                and any(data.get(ANDROID + "mimeType") == "application/vnd.niarim.niashare"
                        for data in f.findall("data"))
                for f in filters
            )
            if not has_launcher:
                errors.append("MainActivity launcher intent filter is missing")
            if not has_niashare_mime:
                errors.append("MainActivity .niashare MIME import filter is missing")

    if errors:
        for error in errors:
            fail(error)
        return 1

    print("PASS: merged release manifest privacy defaults, permission inventory, and exported-component allowlist verified.")
    print(f"PASS: targetSdkVersion >= 36; AD_ID intentionally present; FCM auto-init and Firebase Analytics collection disabled.")
    print(f"PASS: no coarse/fine location permission or BROWSABLE deep-link filter; {len(EXPECTED_EXPORTED)} exported components are explicitly reviewed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
