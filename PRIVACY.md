# Privacy Policy

_Last updated: November 30, 2026_

Handoff Guard has no account, analytics, telemetry, crash reporting, ads or cloud service.

Its only network request is the daily update check: one HTTPS GET of `https://github.com/alexdonh/handoff-guard/releases/latest/download/appcast.xml`, made only by the session at the screen, plus the download when you install an update. Sparkle sends no system profile. GitHub sees your IP address, as with any download.

## What it changes

Only for the user it runs as, and only while that user is in the background:

- `ActivityAdvertisingAllowed` and `ActivityReceivingAllowed` in the per-host `com.apple.coreservices.useractivityd` preferences, the same values the Allow Handoff toggle in System Settings writes. They're put back when the user returns to the screen.
- It restarts that user's own `useractivityd` and `sharingd` processes (and `rapportd` on Repair).
- **Turn On Clipboard Sharing**, only when you choose it, sets `ClipboardSharingEnabled` to true.

## What it stores

`UserDefaults`, domain `io.github.alexdonh.handoffguard`, in each user's own preferences:

| Setting | What it is |
| --- | --- |
| State | Whether this user's Handoff is currently turned off by Handoff Guard |
| Snapshot | This user's two Handoff values from before Handoff Guard turned them off |
| Paused | Whether you chose Pause Protection |
| Icon hidden | Whether you hid the menu bar icon |

## Logs

State changes and errors go to the unified log under `io.github.alexdonh.handoffguard`. They contain no personal data beyond what macOS adds to every log entry.
