Historical build 21 diagnosis. Superseded by HEART_RATE_STREAM.md in build 22; Watch measurements now have a transfer path.

# Coach Oli 0.12.2 (21): Dec 6 relay response

## Pipeline diagnosis before behavior changes

Code inspection finds the missing link: WatchHeartRateMonitor receives real HKLiveWorkoutBuilder readings and displays them locally. WatchLinkClient never transmits those readings to PhoneWatchLink. The Watch sensor workout is always discarded to avoid duplicate workouts. SessionRunner reads the iPhone WorkoutService builder only. An iPhone has no Watch HR source merely because the companion is displaying BPM. This is a confirmed code-path gap, not a verified diagnosis of every historical run.

Both Watch and phone explicitly request Heart Rate read access alongside workout sharing. The workout-sharing check is not a heart-rate read-permission check. HealthKit deliberately does not disclose whether read permission was denied; successful request completion and empty sample queries cannot establish read access. Actual account/device permission state and historical Health workout contents cannot be inspected from this Linux workspace.

## What this release changes

- Adds optional per-run heartRateStatus. New no-sample runs say no_samples. Older null records export not_recorded, without guessing their cause. Actual HR values say recorded. Null values remain null; no synthetic measurements or permission-denied guesses.
- Settings exposes the missing-data state, the Watch-local-only limitation, and where to review Health access. An explicit Review Health access action is disabled outside idle. No new mid-run prompt is added. Existing workout-start authorization behavior remains.
- Summary/history explain missing HR. Help & diagnostics shows a bounded private last-workout log: builder data present/absent, whether a Health workout was saved, and whether at least one associated HR sample was visible after saving. Query failures/empty results are not treated as proof of denied read permission. No raw samples or GPS are logged.
- After saving a Health workout, the linked sample query checks that specific workout, not unrelated ambient Health samples. Historical runs are not retroactively rewritten. The log is private to this installation, not automatically sent to Olivia.

This release makes the missing pipeline explicit and satisfies the “real metrics or an honest reason” branch of acceptance. It DOES NOT add Watch-to-phone HR streaming or claim Watch readings are now saved to the phone workout. A new outdoor run may still report no_samples. The remaining acquisition gap needs transport/mirroring and real-device tests.

## Build 20 addendum

Build 20 already shows a clean dark finish screen with headline, actual stats, effort, Save above Discard, and no photo when MomentFinish is absent. No MomentClimb fallback. That behavior remains. The finish image is still awaited; no substitute was generated.

Screenshots are pending native rendering. Do not call fabricated web mockups device evidence. Requested audit set: actual low-elevation (13m) finish, matching Watch summary and Watch idle. Copy tests check <=50m cannot select an elevation headline. App/Watch installation, screenshots and actual Health behavior remain unverified.

Video delivery decision: BUNDLE all ten app-level clips in the phone app binary, once per installed app version, never in session ZIPs and never downloaded at first launch. At <=3 MB each this budgets <=30 MB of clip payload. The delivered intro-final.mp4 is accepted at 12.4s; playback design must support clips up to approximately 13s, with tap to skip, once-only playback and sound, and Start/Save always available. Watch has no video. Intro and outro each have their own five-item shuffle bag, using only delivered variants. No nonexistent variants will be advertised. This confirms the delivery/size/duration contract; video playback is NOT implemented in this diagnostics release and package flag names remain unconfirmed.

## Verification and install

Python project/schema/source/archive checks pass; new Swift tests cover legacy/null status encoding and recorded-value truthfulness. Swift tests/native builds could not run (Swift/Xcode unavailable). No claim of a physical acceptance pass, paired sensor testing, saved Health samples or screenshots is made.

Version 0.12.2 build 21. Existing bundle IDs, signing Team VX97R2LJGS, dark-only appearance and all existing session/review package types remain. Open Stride.xcodeproj, use Stride scheme on the physical iPhone; install over the current app without deleting its data.
