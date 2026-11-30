# Testing

Manual checks for a Mac with three local users (A, B, C), each signed in to a different iCloud account with an iPhone. Unit tests (`xcodebuild -scheme HandoffGuard test`) cover the state machine; everything here needs real user switching.

For every test, run `sudo scripts/check.sh` before and after. It prints `--status` for every logged-in user plus CPU, idle wakeups and memory of each agent.

## 0. Confirm the keys on this macOS

Do this first on each new major macOS. Handoff Guard relies on these keys; if they changed, update `HandoffGuard/Core/HandoffPrefs.swift`.

- [ ] Toggling System Settings › General › AirDrop & Handoff › Allow Handoff flips both keys between 1 and 0:

  ```sh
  defaults -currentHost read com.apple.coreservices.useractivityd   # ActivityAdvertisingAllowed, ActivityReceivingAllowed
  defaults read com.apple.coreservices.useractivityd                 # ClipboardSharingEnabled, if present
  ```

- [ ] Writing the keys and restarting the services works like the toggle: the services come back within 3 s, Settings shows Handoff off, and an iPhone Safari page no longer shows in the Dock. Then write `true`, restart again, and Handoff works.

  ```sh
  defaults -currentHost write com.apple.coreservices.useractivityd ActivityAdvertisingAllowed -bool false
  defaults -currentHost write com.apple.coreservices.useractivityd ActivityReceivingAllowed -bool false
  killall useractivityd sharingd; sleep 3; pgrep -lu "$USER" -x useractivityd; pgrep -lu "$USER" -x sharingd
  ```

Checked on macOS 27.2 (2026-11-30): both keys present and `1`, `ClipboardSharingEnabled` absent; `useractivityd`, `sharingd` and `rapportd` run per user, `bluetoothd` as root.

## Acceptance

| | # | Scenario | Pass when |
| --- | --- | --- | --- |
| [ ] | T1 | Only A logged in for 24 h | Keys identical before and after; no log entries besides startup |
| [ ] | T2 | A on screen, B logs in with Fast User Switching | Within 1 s A is `yielded` with both keys `false`; B's keys unchanged; B's iPhone Safari page hands off to the Mac |
| [ ] | T3 | Switch back from B to A | A is `active` with its original values; B is `yielded`; A's iPhone hands off; Universal Clipboard works both ways |
| [ ] | T4 | A has Handoff off on purpose, then 5 switch cycles | A's keys are still `false`, state `active` on screen |
| [ ] | T4b | With the agent running, A turns Handoff off in Settings, then switches away and back | A's Handoff is still off |
| [ ] | T5 | A, B and C logged in; 10 switches within 30 s | Exactly one user `active` at the end; no log errors; ≤ 2 restarts per switch |
| [ ] | T6 | `kill -9` B's agent while B is yielded | launchd restarts it within 30 s; B stays `yielded`; switching to B restores it |
| [ ] | T7 | Reboot while B is yielded; B logs in first | B is restored at login |
| [ ] | T8 | Lock screen, sleep, wake, plug in a display | No state changes, nothing logged above debug |
| [ ] | T9 | Performance after 1 h idle, per session (table below) | Every limit met |
| [ ] | T10 | 20 switches over a working day, then normal Handoff use | No Handoff or clipboard failures caused by multiple users |
| [ ] | T11 | Uninstall from A's menu with A on screen, B logged in yielded, C logged out yielded | All three users have their pre-install keys; app, LaunchAgent and `io.github.alexdonh.handoffguard` defaults gone; no reboot |
| [ ] | T12 | With A and B already logged in, A drags the app from the DMG and runs setup | Both agents running without anyone logging out; B yielded within seconds; only one Handoff Guard per session |

T11, logged-out user C: if CFPreferences doesn't persist the restore without a session, fall back to `/usr/libexec/PlistBuddy` as C on `~/Library/Preferences/ByHost/com.apple.coreservices.useractivityd.<HardwareUUID>.plist`, using the saved snapshot.

Watch live while testing:

```sh
log stream --info --predicate 'subsystem == "io.github.alexdonh.handoffguard"'
log stream --info --predicate 'process == "useractivityd" OR process == "sharingd"' | grep -iE 'advert|pboard|handoff|activity'
```

## Performance budget (T9)

| Metric | Limit | How | Measured |
| --- | --- | --- | --- |
| CPU, idle | 0.0% | `top -pid <pid> -stats pid,cpu,idlew -l 60 -s 60` | |
| Idle wakeups | ≤ 1 per minute | `idlew` column, or Activity Monitor › Energy | |
| Memory footprint (includes Sparkle) | ≤ 15 MB (aim 10) | `footprint <pid>` | |
| Work per switch | < 50 ms, within 1 s | the `yielded in … ms` / `restored in … ms` log line | |
| Binary size | < 1 MB | `ls -lh "Handoff Guard.app/Contents/MacOS/Handoff Guard"` | 513 KB |
| Energy Impact | 0 when idle | Activity Monitor › Energy | |

## Updates

Only provable once a second release exists: install release N, publish N+1, then:

- [ ] The user at the screen gets the update alert within a day, or right away from **Check for Updates…**; a user in the background gets none.
- [ ] After installing, that user's Handoff Guard runs the new version and still guards; other sessions keep working and pick it up at their next login.
- [ ] A tampered DMG (bad signature) is rejected.

## Field trial

A week of normal use with a dated failure diary. Turn on **Pause Protection** on alternate days as a control.

| Date | Protection | Users logged in | Failure (what, when) |
| --- | --- | --- | --- |
| | | | |
