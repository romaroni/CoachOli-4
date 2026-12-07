# Stride — functional Apple Watch companion (0.4)

This is the live companion implementation, replacing the earlier design-only
prototype. Open **Stride.xcodeproj**. The functional target/scheme is
**StrideWatch**, and the iPhone target embeds it. Do not use the old
StrideWatchDesign project for this release.

## What runs where

The iPhone owns the real workout, GPS/motion distance, interval clock, imported
Olivia recordings, Spotify mixing and saved history. Keep it with you. The Watch
shows those actual metrics and sends pause/resume, replay, next-interval, end and
save commands. The Watch does not independently record sensors or play the
coaching files. It does not invent a heart-rate number.

This maintains the already-tested iPhone audio path. Start Spotify on iPhone;
use headphones connected to the iPhone for music and Olivia.

## Install both sides

1. Open Stride.xcodeproj in Xcode 26.
2. If your installed iPhone app uses a different bundle identifier, open
   **Config.xcconfig** in the left sidebar and set STRIDE_BUNDLE_IDENTIFIER to
   that exact identifier. The phone ID, Watch ID suffix and companion mapping
   all derive from this setting. Do not override only one target's identifier.
3. Select the Stride target → Signing & Capabilities → your development team.
   Do the same for the StrideWatch target. Both must use the same team.
4. Choose the **Stride** scheme and your iPhone, then Run to update the phone
   app and build its embedded Watch app. Retain the current phone installation
   to preserve training data; do not delete it.
5. On your iPhone, open Apple's Watch app → My Watch. If Stride appears under
   Available Apps, tap Install. Automatic App Install can also install it.
6. To deploy directly from Xcode, choose the **StrideWatch** scheme and your
   paired physical Watch in the destination dropdown, then Run. Keep both
   devices unlocked/nearby during installation. If requested, enable Developer
   Mode under the Watch's Settings → Privacy & Security and follow the restart.
7. Open Stride on the iPhone and Watch once after updating. The older demo app
   was called Stride Preview; the live companion is called Stride.

Minimums: iPhone iOS 26; Watch watchOS 11; Xcode 26. Signing/install behavior still
needs verification on the user's paired devices; no native build was available
in the authoring environment.

## Use

- Import/create your training session on iPhone as before.
- Start from the iPhone, or leave Stride open in the foreground on iPhone and
  tap Start run on the Watch. Approve any workout/location/motion prompts on
  iPhone. Wait for Running before locking the phone.
- Fresh Watch data shows the actual interval, remaining time or distance target,
  total active time, distance and coaching instruction. The clock interpolates
  at most two seconds between updates; distance is never guessed by the Watch.
- Pause/resume controls affect the phone's real workout and coaching playback.
  Replay Olivia restarts that interval's clip on iPhone. Next interval and End
  require confirmation. Interval changes and completed runs trigger haptics
  while the Watch app is active.
- End opens a real summary. Enter effort and optional notes on the Watch, choose
  whether to also save to Health, and Save run. The phone retains the local
  record. You can instead finish the summary on the phone. Unsaved text entered
  in the phone's summary form is not mirrored to the Watch; finish on one device.
- The phone's Today screen reports paired/installed/connected Watch status.

## Connection behavior

Controls require a current connection and fresh state. Old/cached metrics are
labelled Last known. Refresh fetches current phone state; there are no sample
workout values in this app. When the Watch is visible it polls every five seconds
as a fallback to live updates, and stops polling when inactive.

Requests have a UUID, issue time, phone-process identity, run identity, and
interval identity for replay/skip. Commands expire after 15 seconds and are
rejected if the run/interval changed. Recent receipts suppress duplicate request
IDs. Offline commands are never queued using background user-info transfers.
If a request times out, the UI says the outcome is unconfirmed and asks for a
refresh; it never silently repeats a potentially applied action.

Native connectivity can fail when devices are out of range, the phone app was
force-quit, permissions/setup are incomplete, or an app version is mismatched.
Reopen both apps and Refresh. The Watch companion does not keep itself executing
as an independent HealthKit workout while the wrist is down; reopening it fetches
current state. The workout itself continues on the iPhone using its existing
HealthKit/location/audio path. Full standalone Watch workouts, Watch heart rate,
complications and independent Watch Spotify routing are outside this version.

## Validation and device check

The shared Swift tests cover the actual command guards, freshness, serialization
and receipt ledger, alongside the existing workout-clock and ZIP tests. Run:

```sh
swift test
xcodebuild -project Stride.xcodeproj -scheme Stride -sdk iphoneos CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Stride.xcodeproj -scheme StrideWatch -sdk watchos CODE_SIGNING_ALLOWED=NO build
```

Python project/schema/embed/bundle checks were run here. Swift/Xcode are absent
here, so the Swift tests, builds and paired-device flow remain unexecuted.

On real devices verify a short run: start, lock phone, compare time/distance,
pause/resume, replay a real clip over Spotify, confirm skip, end and save once.
Then reopen both apps and verify the saved record. Disconnect/reconnect once and
confirm stale controls are disabled and refresh restores the actual run state.
This short connected check is not the previously declined endurance test.

## Apple references

- [Watch Connectivity](https://developer.apple.com/documentation/watchconnectivity)
- [Immediate messaging and waking the phone](https://developer.apple.com/videos/play/wwdc2021/10003/)
- [Paired Watch project and companion identifiers](https://developer.apple.com/documentation/technotes/tn3157-updating-your-watchos-project-for-swiftui-and-widgetkit)
