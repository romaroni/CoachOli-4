Coach Oli 0.14.0 (24): Apple Health recovery and history. Read APPLE_HEALTH_RECOVERY.md first.

SIGNING: you switched to romaroni@mac.com; its Team ID has not been provided here. This source retains the last known ID VX97R2LJGS. Select/keep the SAME Team as your currently installed app before updating. Do not delete the app again.

Read HEART_RATE_STREAM.md for the new Watch-to-phone measurement series, active-window aggregation and Health comparison limits. Update BOTH phone and Watch. Native compilation and physical acceptance remain pending.

# Coach Oli — Run with Olivia (0.14.0, build 24)

Personal iPhone running app with a **functional Apple Watch companion**, saved
GPS route maps and an Olivia goals/performance/app-feedback report workflow. Muse
supplies session ZIPs, including generated Olivia guidance. The phone owns the
workout and audio; the Watch shows actual metrics and controls it. The earlier
Watch UI prototype is no longer the installation target for this release.

Dark mode is the only appearance. See COPY_ASSET_PASS.md for the current copy/layout pass and missing finish artwork. See **COACH_OLI_RELEASE.md** for the current release; older capability notes below are historical.

## Install/update

Open **Stride.xcodeproj** in Xcode 26 or later. The scheme remains **Stride**; the installed display name is **Coach Oli**. If you changed the phone bundle ID in an
older build, set **STRIDE_BUNDLE_IDENTIFIER** in **Config.xcconfig** to that exact
ID. Choose the same signing team for **both Stride and StrideWatch targets**.
The Watch ID and companion mapping derive from the shared setting.

Run **Stride** on your iPhone first, then **StrideWatch** on your paired Watch.
The phone embeds the Watch app, which may also appear under Available Apps in
Apple's Watch app on iPhone. Keep the installed phone app and same bundle ID to
retain recordings/history. Full installation steps are in **WatchApp/README.md**.
Requires iOS 26+, watchOS 11+, Xcode 26+.

The source is implemented and project/schema checks pass. **It has not been
compiled or device-tested here:** this workspace has no Swift/Xcode. The old
probe's device passes are not verification of this new companion. See
VALIDATION.md and run the native checks on your Mac.

## Phone

- Today: next-run targets and notes, Monday–Sunday progress, last completed run and optional goal countdown, with Olivia’s avatar.
- Plan: calendar, session editor, ordered time/distance intervals, clip assignment.
- Audio: imported recordings and Spotify ducking; no Spotify developer login.
- Progress: saved runs, GPS route maps, totals, chart, effort and notes.
  Open a saved outdoor run to pan/zoom its route or explicitly export a GPX file.
- Muse: session ZIP import, coaching request export, and Olivia review import.
  Reviews cover goals/objectives, actual previous-session performance and app
  feedback; applying a reported goal is a choice on the import preview.

Large workout controls provide pause/resume, replay, next interval and end. Saving
keeps a local summary and can also save a Health workout. Guidance pauses with
the run and resumes at its previous position. Muse/session/audio data is local
until explicitly exported. No direct Muse API or automatic external upload.

The Olivia set includes welcoming, focused, encouraging, recovery, celebration,
outdoor and treadmill imagery. The app icon and palette are retained. The
seven-asset gallery is at Design/Olivia-Set/index.html.

## Watch

Shows actual phone interval, countdown/distance target, elapsed time, distance
and coaching instruction. Controls pause, resume, replay Olivia, confirm a skip,
end, and save effort/notes/optional Health copy. There are no sample metrics.

Start a new run with Stride open on the iPhone so setup/permission prompts can be
handled. Then lock the phone and use the Watch. **Carry the iPhone**: this version
is a connected companion, not an independent Watch workout recorder. Spotify and
Olivia audio stay on the phone/headphones. Watch sensor heart rate is not included.
Disconnected data is labelled Last known, controls require fresh state, commands
are run-bound/expiring/deduplicated, and failed requests are never queued offline.

## Muse packages

Give Muse **MUSE_PROMPT.md**, **SESSION_PACKAGE_SPEC.md** and
**Examples/session.schema.json**. Muse generates a real ZIP containing one
session.json at the root plus real generated spoken clips under audio/.
Import in Stride → Muse. Text-only packages can use audio: [].

Examples/stride-example-session.zip is a format demonstration with a clearly
labelled sample chime and an example date. It is not personalized training.
The Watch integration does not change the session ZIP or saved-data format.

## Tracking and recovery limits

Outdoor runs now store filtered timestamped GPS points and show route maps.
Pauses or GPS gaps over 20 seconds create separate segments; implausible jumps,
stale fixes and poor accuracy are rejected. Fixes are sampled at most every two
seconds with a 30,000-point limit (partial-map status is shown if reached).
Treadmill distance is estimated from phone motion or manually entered; indoor
runs have no GPS route. Older versions did not retain coordinates, so old routes
cannot be reconstructed from their distance totals. Health's own statistics may
differ from app summaries. MapKit loads Apple basemap tiles; offline map display
depends on cached map data, while GPS point recording does not need those tiles.
HealthKit can generate samples/activity effects during a session even if its
final builder is discarded.

Atomic local writes and 15-second/interval checkpoints preserve a partial run
summary after interruption. They do not automatically restore a live HealthKit
workout after a crash; final seconds may be missing. Deleting the app removes its
local data. A saved-data load error preserves the original and disables changes.

## Native verification

```sh
swift test
xcodebuild -project Stride.xcodeproj -scheme Stride -sdk iphoneos CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Stride.xcodeproj -scheme StrideWatch -sdk watchos CODE_SIGNING_ALLOWED=NO build
```

Python artifact checks: `python3 Scripts/validate.py` (requires jsonschema).
Swift tests cover the real core clock/ZIP implementation and the new Watch
protocol. Device verification is needed for actual audio, background execution
and connectivity. The previously declined 30–45 minute test was not performed.


## Ask Olivia for goals, performance and app feedback

There is still no direct messaging integration to Muse. The available tools
cannot send her a message or read the user's phone history. Forward
**OLIVIA_REVIEW_REQUEST.md** plus **request-for-olivia.json**, exported from
Stride → Muse → Prepare request for Olivia. The request includes the actual
saved goal, plan, performance summaries and explicit questions.

Give her **COACH_REVIEW_SPEC.md** and **Examples/coach-review.schema.json** from
the updated Muse kit. She returns olivia-review.json. Preview/import it in the
Muse tab; objectives appear on Today and full performance/app feedback remains
available in the saved review. Session ZIPs and her generated audio are unchanged.
No report or actual performance is invented by this app.

History and coaching-request exports omit routeSegments and routeTruncated.
They still include effort and personal notes. Exact GPS positions/timestamps
are shared only through the separate explicit GPX export action. New optional
saved-data fields allow old history/checkpoints to load without route data.


Latest: 0.7.0 (11) adds interval coaching metrics, final cool-down completion confirmation, optional start times, plan schema export and explicit unavailable values. History export uses a version-2 goal/runs envelope. See RUN_METRICS_SPEC.md and PLAN_IMPORT_SPEC.md; native verification checklist is DEVICE_TEST_CHECKLIST.md.


Latest 0.8.0 (12): pinned session progress and Lock Screen/Dynamic Island Live Activity, via embedded StrideLiveActivity target. Choose the same signing Team for all three targets. Read LIVE_ACTIVITY.md for behavior/limits and WATCH_INSTALL_DIAGNOSTICS.md for the unresolved Watch installation.


Latest 0.9.0 (13): compact Watch run page with total session progress and actual Watch heart rate, separate More controls and Watch Health permissions. Update both apps. Read COMPACT_WATCH.md; sensor session is discarded and readings are display-only on Watch, not newly mirrored into phone history. Native device checks remain pending.


Latest 0.10.0 (14): interface v2. Four tabs: Today, Plan, Progress, Olivia. File imports and sharing now live in Today > Settings > From Olivia; music and Help & diagnostics in Settings. Guidance is inside sessions. Read INTERFACE_V2_IMPLEMENTATION.md. Native build/layout verification remains pending.
