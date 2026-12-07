# NIARIM Android / Google Play compliance tools

This integration runs two independent static scanners against the NIARIM repository. The scanner source trees are downloaded to a temporary directory during each run; neither tool is copied into the Android app, Flutter dependencies, or APK.

## Installed scanners

| Tool | Pinned release | Role | License |
|---|---|---|---|
| [app-store-compliance](https://github.com/mjmirza/app-store-compliance) | `v2.5.7` / `f6cb4a7de70c08f76599d7fe1536b8597481343a` | Main pre-submission guard for Android and Google Play, plus cross-platform privacy and rejection-pattern checks | OpenRoots Agent License 2.3 (ORA 2.3) |
| [playcheck](https://github.com/kotaroyamazaki/playcheck) | `v0.1.0` / `d8c9ab72102d383ee4d609735732bdcaefd310ad` | Independent Android-focused CLI scan of manifest, SDK, privacy, security, permissions, billing, and related code patterns | MIT |

The versions are pinned to source commits so a future upstream release cannot silently change the rules used by an existing scan.

## Run locally

Requirements: Bash, Git, Python 3, Go 1.22 or newer, and network access to GitHub and Go modules.

From the repository root:

```bash
bash scripts/google_play_compliance_scan.sh .
```

Reports are written to `build/google-play-compliance/` by default. To choose another location:

```bash
bash scripts/google_play_compliance_scan.sh . --output-dir /tmp/niarim-google-play-report
```

By default, policy findings are reported but do not fail the command. After the initial findings have been reviewed and false positives are understood, run with `--enforce` to return a failing exit code when either scanner reports findings:

```bash
bash scripts/google_play_compliance_scan.sh . --enforce
```

A scanner execution error is always reported as an error, even in non-enforcing mode.

## GitHub Actions integration

`.github/workflows/google-play-compliance.yml` runs on relevant pushes to `dev_branch`, pull requests targeting `main` or `dev_branch`, and manual `workflow_dispatch` runs.

Each run uploads:
- `app-store-compliance.log`
- `playcheck.log`
- `playcheck.json`
- `summary.md`

The artifact is retained for 14 days. Findings are initially non-blocking so existing CI and feature work are not unexpectedly stopped by heuristic warnings. The scan summary emits a GitHub Actions warning when findings are present. Once the initial report has been reviewed, the workflow can be changed to pass `--enforce`.

## Important coverage limits

These tools inspect source files and build configuration. They do not connect to Play Console and cannot prove that:
- the Data safety form matches actual production network traffic;
- the privacy policy and store listing are accurate and accessible;
- Google Play Billing purchases, subscriptions, acknowledgement, cancellation, and restore flows work in a release build;
- account deletion works end-to-end on a real account and removes the required data;
- consent dialogs and ad SDK behavior are correct on-device;
- the app meets current target-API, testing, listing, or reviewer-access requirements at the moment of submission.

Treat each finding as a lead to verify, not an automatic legal or policy verdict. Treat a clean scan as only one part of the release review.

## License and distribution notes

- `playcheck` is MIT-licensed.
- `app-store-compliance` is distributed under ORA 2.3, not MIT or Apache-2.0. The license summary describes use inside one's own agent or automation, requires attribution and preservation of the license/version notice, and restricts reselling or repackaging the tool itself as a competing product. The integration downloads and executes it temporarily for NIARIM development; it does not bundle the tool in NIARIM or redistribute it as an end-user feature. Review the [full ORA 2.3 terms](https://openroots.org/licenses/ora/2.3) before changing that arrangement.
- Neither scanner is affiliated with Google. A scanner result is not a guarantee of Google Play approval.
