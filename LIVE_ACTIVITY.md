# Session progress and Live Activity — 0.8.0 (12)

The run screen has a fixed top progress bar. Each interval is equally weighted; the current interval contributes elapsed/target time or distance/target distance. The formula is (intervals passed + current interval fraction) / interval count. Skipping advances position through the plan, not successful completion. Ending early leaves progress partial; explicitly marking a final cool-down complete produces a completed summary without inventing measurement data.

Starting a run requests a local ActivityKit Live Activity when enabled for Stride. The embedded StrideLiveActivity WidgetKit extension renders the Lock Screen and compact/expanded/minimal Dynamic Island layouts. Progress comes from the same calculation as the app. Dynamic Island requires supported iPhone hardware; Lock Screen rendering can be available on other supported iPhones.

Pause, resume, skip and boundary updates are sent immediately. Ordinary running snapshots are coalesced to at most one local update every five seconds. iOS controls presentation and may throttle/delay updates. Percentages are snapshots, not an extrapolated timer that can advance while the app is suspended. Running content becomes stale after 30 seconds without an update, then shows delayed status; paused content stays static. The Live Activity is supplemental display, never a workout clock or audio scheduler.

Ending a run ends the activity, which is eligible for dismissal after 60 seconds. On process relaunch, abandoned activities are removed because the recovered workout is a summary, not silently resumed. Tapping activity content uses stride://run to open the active/recovered run. No buttons in the island issue background workout commands. No push server, network integration or Live Activity push token is used.

## Xcode setup

Select the same signing Team for ALL THREE targets: Stride, StrideWatch, StrideLiveActivity. The extension bundle id is derived from the existing phone id with .liveactivity. Keep the phone id unchanged to retain local data. Build the Stride phone scheme; it embeds both companion targets. Minimum iOS remains 26.0 and watchOS remains 11.0.

## Physical iPhone verification (pending)

- Build all targets; run core tests with swift test on Mac.
- Start a disposable mixed timed/distance session. Verify the top bar stays pinned while scrolling and percentage follows the equal-interval formula.
- Lock the phone and inspect Lock Screen and Dynamic Island; expand the island. Compare with the current app percentage, allowing for update latency.
- Pause, wait, resume, skip and end. Paused progress must not advance. Skips advance position but do not mark a skipped workout successful. Final content shows Complete or Ended accurately.
- Tap the Live Activity to reopen the run. No second run should start.
- Disable Live Activities for Stride: workout timing/audio/Spotify must still work and the run screen should explain unavailability.
- Relaunch after interrupting a workout: recovered summary and removal of stale activity, no automatic workout restart.
- Test long sessions and interruptions: iOS may delay activity updates; stale content must identify that fact. This feature does not keep an otherwise suspended app alive.

Swift/Xcode and physical devices are not available in the Linux build workspace; native compilation, ActivityKit presentation, signing and installation are not verified there.
