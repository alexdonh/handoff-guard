# Security Policy

## Supported versions

Only the latest release gets security fixes.

## Reporting a vulnerability

Please **don't open a public issue** for a security problem.

Report it privately through [GitHub Security Advisories](https://github.com/alexdonh/handoff-guard/security/advisories/new). Include the Handoff Guard and macOS versions, steps to reproduce, and what an attacker gains. You'll get a reply within 7 days.

## How Handoff Guard is built

- The agent runs as each logged-in user, never as root. It changes only that user's own Handoff preferences and signals only that user's own processes.
- No private APIs and no entitlements. The only network access is the update check. It isn't sandboxed because it writes another app's preference domain; it uses the hardened runtime.
- First-run setup asks for an admin password once, through the standard macOS prompt. It runs [install.sh](HandoffGuard/Resources/install.sh) as root, which only copies the LaunchAgent into `/Library/LaunchAgents` and starts it in logged-in sessions.
- [uninstall.sh](HandoffGuard/Resources/uninstall.sh) runs as root to remove the files, and runs the app as each user to put their settings back.
- Updates use [Sparkle](https://sparkle-project.org) 2 over HTTPS. Each update is signed with an EdDSA (ed25519) key, and Sparkle rejects any update whose signature doesn't match the public key built into the app. The private key is stored only as a CI secret.
- Release builds are signed with Developer ID, notarized by Apple, and built by [GitHub Actions](.github/workflows/release.yml) from tagged commits in this repository.
