# Security Policy

## Supported versions

Only the latest release gets security fixes.

## Reporting a vulnerability

Please **don't open a public issue** for a security problem.

Report it privately through [GitHub Security Advisories](https://github.com/alexdonh/handoff-guard/security/advisories/new). Include the HandoffGuard and macOS versions, steps to reproduce, and what an attacker gains. You'll get a reply within 7 days.

## How HandoffGuard is built

- The agent runs as each logged-in user, never as root. It changes only that user's own Handoff preferences and signals only that user's own processes.
- No private APIs, no entitlements, no network access. It isn't sandboxed because it writes another app's preference domain; it uses the hardened runtime.
- The installer needs an admin password once. Its `preinstall` and `postinstall` scripts run as root only to stop and start the LaunchAgent in logged-in sessions ([pkg/scripts](pkg/scripts)).
- `uninstall.sh` runs as root to remove the files, and runs the app as each user to put their settings back.
- Release builds are signed with Developer ID, notarized by Apple, and built by [GitHub Actions](.github/workflows/release.yml) from tagged commits in this repository.
