# Handoff Guard

Keeps Handoff, Universal Clipboard and Apple Watch unlock working on a Mac with more than one user logged in.

On macOS, these features tend to stop as soon as a second user logs in with Fast User Switching, and only a reboot brings them back. Each logged-in user runs their own Handoff services, and the background sessions compete with the one at the screen. Handoff Guard runs in every user session and makes sure only the user at the screen takes part in Handoff:

- When your session moves to the background, it saves your Handoff setting, turns Handoff off for you only, and restarts your Handoff services so they stop right away.
- When you come back to the screen, it puts your setting back exactly as it was and restarts the same services.
- While you're at the screen, it changes nothing.

It has no settings, uses no private APIs and no root daemon. Its only network request is a daily update check. Idle, it uses no CPU: it only wakes when users switch.

Requires macOS 14 Sonoma or later.

## Install

1. Download `HandoffGuard-<version>.dmg` from the [latest release](https://github.com/alexdonh/handoff-guard/releases/latest).
2. Open it and drag **Handoff Guard** to **Applications**.
3. Open Handoff Guard, press **Set Up** and enter an admin password once.

That covers every user on the Mac, now and in the future: setup installs a LaunchAgent that starts Handoff Guard in every user's session, including sessions already logged in, so nobody has to log out. macOS shows a "Background Items Added" notification; leave Handoff Guard turned on in System Settings › General › Login Items & Extensions.

The app is signed with Developer ID and notarized by Apple.

## Updates

Handoff Guard checks for updates once a day using [Sparkle](https://sparkle-project.org), only in the session at the screen. **Check for Updates…** is also in the menu. After an update, the user who installed it runs the new version right away; other logged-in users get it at their next login.

## Menu

A small icon in the menu bar:

- **Repair Handoff Now** restarts your Handoff services, a reboot-free reset for your user. If only iPhone to Mac fails, restart the iPhone instead.
- **Turn On Clipboard Sharing** shows up only if Universal Clipboard has been switched off behind your back (`ClipboardSharingEnabled = 0`).
- **Pause Protection** puts your Handoff setting back and stops Handoff Guard for your user until you resume.
- **Hide Menu Bar Icon**. Open Handoff Guard from Applications to bring it back.
- **Check for Updates…**
- **Uninstall Handoff Guard…** (see below).
- **Quit for This Session**. It starts again at your next login.

The icon shows a warning when Handoff Guard can't act: Handoff is managed by your organization's profile, the Handoff settings look different on this macOS, or clipboard sharing is off.

Your own choice always wins. If you turned Handoff off, it stays off.

## Uninstall

Choose **Uninstall Handoff Guard…** in the menu and enter an admin password, or run:

```sh
sudo bash "/Applications/Handoff Guard.app/Contents/Resources/uninstall.sh"
```

Either way, it puts every user's Handoff setting back first, including users who aren't logged in, then removes the app and the LaunchAgent. No reboot needed.

## Known limits

- **iPhone-side bugs.** If iPhone to Mac clipboard stops while Mac to Mac still works, the iPhone stopped advertising. Restart the iPhone; the Mac can't fix it.
- **Fast User Switching on macOS 26** has its own bugs, such as the lock screen snapping back to another user. They're unrelated to Handoff Guard.
- **AirDrop** to a user in the background is interrupted when their services restart.
- **Shared Bluetooth state.** If the system Bluetooth service itself keeps stale state, Handoff Guard can't reset it without root.
- **Identity services and proxies.** On macOS 26.1, a proxy setting has broken Apple's identity services for some people; turning off Auto proxy discovery fixed it.

## How it works

One small AppKit agent, started in every GUI session by a global LaunchAgent (`/Library/LaunchAgents/io.github.alexdonh.handoffguard.plist`, installed by first-run setup). It listens for `NSWorkspace` session notifications and checks whether its session is on the console. When it moves to the background, it writes `ActivityAdvertisingAllowed` and `ActivityReceivingAllowed` to `false` in the per-host `com.apple.coreservices.useractivityd` domain (what the System Settings toggle writes) and sends SIGTERM to that user's `useractivityd` and `sharingd`, which launchd relaunches. Its state is saved before anything changes, so a crash or reboot can't lose your setting.

`HandoffGuard --status` prints the current state as JSON. Logs: `log stream --predicate 'subsystem == "io.github.alexdonh.handoffguard"'`.

## Build from source

```sh
brew install xcodegen
xcodegen generate
xcodebuild -scheme HandoffGuard test -destination 'platform=macOS'
scripts/install-dev.sh            # build into /Applications and set up (or restart the agents)
sudo bash HandoffGuard/Resources/uninstall.sh
```

Requires Xcode 26 or later. See [TESTING.md](TESTING.md) for the manual test checklist.

## Releasing

```sh
scripts/release.sh 1.0.0          # bump version + build number, write CHANGELOG entry, commit, tag
git push origin main v1.0.0       # CI builds, notarizes and publishes the DMG
```

One-time setup: `build/dd/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys --account handoffguard` prints the public key; put it in `SU_PUBLIC_ED_KEY` in `Config/Base.xcconfig` (until then, updates are off). `generate_keys --account handoffguard -x sparkle.key` exports the private key for the `SPARKLE_ED_KEY` secret; delete the file afterwards and keep a backup of the key, or installed copies can never update again.

Release notes come from the `## Unreleased` section of `CHANGELOG.md` if there is one. Otherwise they're generated from `feat:`/`fix:`/`perf:` commits since the last tag. `.github/workflows/release.yml` lists the secrets it needs. A manual run of that workflow is a dry run.

## Support

Handoff Guard is free and open source. If it's useful to you, you can support it:

[![GitHub Sponsors](https://img.shields.io/badge/GitHub%20Sponsors-ea4aaa?logo=githubsponsors&logoColor=white)](https://github.com/sponsors/alexdonh)
[![PayPal](https://img.shields.io/badge/PayPal-003087?logo=paypal&logoColor=white)](https://paypal.me/alexdonh)

## Acknowledgements

- [Sparkle](https://sparkle-project.org) for updates (MIT). Full notices in [Acknowledgements.txt](HandoffGuard/Resources/Acknowledgements.txt), also shown in the app's About window.

## License

[Apache-2.0](LICENSE)
