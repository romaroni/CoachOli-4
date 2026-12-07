# Compact Watch run display — 0.9.0 (13)

The active Watch page has no ScrollView. It dedicates its available height to interval title and target, total session percentage/bar, active time, distance, live BPM, and Pause/Resume. The Olivia portrait is a small header accent. Typography/spacing reduce for shorter displays; 44-point action targets remain. More (…) opens a separate Controls sheet with replay, skip/end confirmations, Refresh, sensor status/retry and coaching messages. Idle/summary screens still scroll when necessary.

Session progress is the phone's authoritative equal-interval fraction, shared with the phone run screen/Live Activity. It is not independently reconstructed on Watch; old phone snapshots without the optional field show unavailable. Stale/disconnected phone snapshots are labeled LAST KNOWN and workout controls are disabled. The Watch only extrapolates a fresh timed countdown/elapsed display by up to two seconds as before; distance/progress are snapshots.

## Heart-rate source

WatchHeartRateMonitor requests Watch Health access for workouts and reading heart rate. On receiving a fresh active phone run while the Watch app is open, it starts a local running HKWorkoutSession with an HKLiveWorkoutBuilder to obtain actual recent Watch heart-rate samples. The iPhone continues owning interval timing, GPS/motion distance, music/guidance and the saved run.

This sensor-only Watch workout is always discarded; no duplicate Watch workout is saved. Its presence can appear in the Watch's system workout status while measuring. Phone pause/resume is forwarded to the sensor session; ending the phone run stops it. If phone updates stop for 60 seconds, the sensor session is stopped to avoid indefinite background operation. Opening/refreshing the Watch app can restart it when the run is still active. Samples older than 15 seconds or invalid values display an em dash. Health read denial cannot be distinguished from no samples by HealthKit: Controls shows status and offers Retry, but revoked Health permissions must be restored in system settings. A sensor failure does not pause or end the phone run.

The new Watch sensor readings are used for the Watch display. This release does not mirror that auxiliary workout or merge its samples into the iPhone's saved workout/history heart-rate statistics. Existing phone statistics still reflect samples actually supplied to its own builder; they can remain null. The display is not a medical monitor.

## Install

Update BOTH phone and Watch to 0.9.0 (13). Keep the existing bundle identifiers and signing team. The Watch target now includes HealthKit entitlements, purpose strings and workout-processing background mode. Choose the same signing Team for Stride, StrideWatch, StrideLiveActivity; build the Stride phone scheme and deploy StrideWatch to your physical Watch when available. Approve Watch Health permissions when a run is active. No real run starts merely from opening the Watch app.

## Native verification still required

This environment lacks Swift/Xcode and devices. Python project checks verify file/target membership, matching versions, Watch HealthKit configuration and the shared optional progress field. Two new Swift protocol tests cover legacy decoding and heart-rate freshness, but are not executed here.

On a physical Ultra 1 and at least one smaller Watch:
- All main stats and the 44-point Pause and … controls fit without scrolling. Check long interval titles, 1+ hour elapsed time and larger text settings.
- Update both apps; confirm progress matches iPhone, freezes when paused, and marks stale after link loss. Old phone builds show progress unavailable rather than fabricated.
- Start a disposable run, approve Health access on Watch. Confirm real BPM appears when worn; compare with another trusted reading. With no reading, denied permission, off-wrist or stale sample: em dash, never a frozen live number.
- Verify simultaneous phone timing/audio and Watch sensor session on device. The auxiliary session is not a mirrored workout; interoperability and system workout interruptions must be checked. If another workout takes over or sensor collection fails, phone control remains usable and the sensor status explains failure.
- Pause/resume and end from both devices; no second Health workout after Save. Stop the phone app/link: Watch sensor ends after the 60-second watchdog. Check reconnect/retry and changing runs.
- Replay/skip/end via Controls, cancel/confirm dialogs, connection errors and busy feedback. Commands retain original run/block fences and do not execute against a later interval/run.
