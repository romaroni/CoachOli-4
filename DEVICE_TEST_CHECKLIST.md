# Build 24 recovery and history — pending native checks

- Keep the currently installed bundle ID and signing Team (user switched to romaroni@mac.com; new Team ID not known here). Install over current app; do NOT delete app/data.
- Test Health read permission granted, denied, limited and later changed. Empty results must not claim denied read authorization. Import must request workout/HR/distance READ access only and never write/delete Health data.
- Preview Coach Oli/Stride workouts back to Nov 8, select and import. Verify exact dates, Health duration/distance/HR/source. Confirm no invented effort, notes, plan/interval completion or route.
- Turn off source-only filter and review three years of running/walking history. Selection starts empty. Test import/cancel while HR queries are running; leaving/canceling must not commit a partial import.
- Exact workout IDs must not import twice, including native runs with healthWorkoutID. Timestamp overlap is a warning, not an automatic fabricated session match. Confirm manually reported same-day overlaps are flagged.
- Unknown distance and HR remain null. Read HR only through a predicate for that exact Health workout. Retain Health manual-entry provenance.
- Check source-separated running/walking totals, monthly and 28-day views with unknown distance, old app data, empty history and repeated imports. Removing a local copy must leave Health untouched.
- Prepare history and Olivia request exports. healthWorkouts must be separate, source-labelled and include nulls. No automatic upload. Review summaries must not infer clinical status or running-only pace from mixed-format history.
- Compile phone/Watch/Live Activity. Retest HR stream, Health saved UUID retention, GPS/audio and existing Plan/run controls. No actual Health recovery or native build has been executed here.

# Build 22 native acceptance — all pending

- Compile/install Stride and StrideWatch build 22 over existing data, same Team. Check Health read and HR write authorization from idle Settings.
- Record an outdoor Watch run, pause/resume, and ensure pause/pre/post readings are excluded. Export actual HR average/max/count.
- Disconnect during capture, end then reconnect: persisted batches must arrive without double counting, including after Save or after a new run begins. A late old batch must never change the new run.
- Save to Health with all currently available readings: compare that same workout's statistics to app mean/max within 1 bpm. If different, inspect heartRateHealthNote; no silent match.
- Save before queued readings arrive and confirm exported note explains Health count at Save versus later app count. Check Health denial, no-Health save, interrupted save, Watch app restart, phone checkpoint recovery, and discard.
- Verify no duplicate Health workout is saved by the Watch. Verify its live BPM display is unchanged.
- Phone-only run: null average/max and no_samples. No fake/ambient HR.
- Regenerate the export after all late transfers before sending Olivia the Run 14 result. No Run 14 device result exists in this workspace.

# Additional 0.12.2 heart-rate checks — pending

- Build on Mac first. Review Health access from idle Settings. With read access denied, confirm no UI claims that denial can be detected and no new mid-run prompt is added.
- Run outdoors with the Watch. Compare Watch live BPM, phone saved workout in Health, private last-workout diagnostic and history/coach-request exports. This release does not transmit Watch HR; no_samples is expected if the phone builder has none.
- Save once with Health enabled and once locally only. A saved workout query must be scoped to that workout. Inspect diagnostics for builder presence, saved ID and linked samples visibility. Empty results must not imply read denial.
- Ensure unavailable average/max remain null. Older runs with no diagnostic should export not_recorded, not a fabricated cause. Real builder metrics should export recorded.
- Capture actual low-elevation finish, matching Watch summary and idle screenshots for Olivia. No native screenshots were produced here.

# Additional 0.12.1 copy/asset checks — pending on device

- Build both targets and verify the active Watch status begins at the top with no title bar; heart rate, progress and Pause remain visible.
- Confirm the phone has exactly one session progress bar, with countdown/Next/block position intact.
- Finish a run with 13m, 50m and >50m recorded elevation; verify no elevation headline at <=50m. Check partial run, explicit Book Two title, missing-distance/time fallback and cached headline on re-opening summary.
- Complete multiple runs in a copy category and verify no template repeats until the bag is exhausted, including after an app relaunch. Watch refresh must not rotate the summary headline.
- Verify no cycling image on ordinary finish or recap. Until moment-finish.jpg is supplied, finish remains dark with actual metrics and Save above Discard. Climb remains for milestones.
- Verify Watch next-run date/time and no-session rest state with phone timezone and daylight-saving changes.

# Coach Oli 0.12.0 release checks — pending on Mac/devices

- Build Stride for the physical iPhone and StrideWatch for the paired Watch, using the same Team and existing bundle IDs. Confirm embedded Live Activity and Watch targets build. Launch the Stride scheme for normal use.
- Install over existing data without deleting the app. Verify goals, all history, audio assignments and old imported sessions remain present.
- Confirm every phone screen and Live Activity stays dark with the device appearance set to Light. Verify labels, red buttons and supplied Olivia images.
- Check Today with no sessions, future sessions, mixed/time/distance targets, no goal, past goals and Monday/Sunday/year boundaries. Check actual last-run stats and weekly totals.
- Start a run on a small iPhone and with large text. Verify progress, timer, cue, metrics, Pause and all secondary controls fit; route and full cue open as sheets. Check VoiceOver.
- Test preparation, pause/resume, Next, Replay, End confirmation, partial finish, confirmed cooldown completion, save/discard, treadmill correction and GPS map.
- Test missing/invalid optional audio, full briefing before Start, mandatory cue preemption, Spotify ducking, interruptions and no audio overlap. Phase overlays must not stop clock/GPS or block controls.
- Import old session/review/plan packages and new optional-phase/briefing packages. Import a text-only coach message and one with actual audio; reject missing files, unsafe paths and recap without runID.
- Verify valid rest notes only appear on actual rest days. Goal milestones appear once; imported recaps show actual linked metrics. No fabricated measurements.
- Test paired Watch metrics, controls and real heart rate, including pause/resume/disconnect/reconnect. The signing-integrity issue needs separate physical-device verification.

No item above has been marked passed by this Linux workspace. Do not delete existing app data as a troubleshooting step.

# Native validation for 0.7.0

Pending on Mac/iPhone: run `swift test` from the project folder for the core regression suite, then build both targets in Xcode.

On a short disposable session (do not alter your real schedule):
- Run/walk/cooldown with explicit activity, short separate guidance clips. Test pause/resume, skip, manual end, automatic end and replay. Spotify continues/unducks as before.
- End in final cooldown after completing preceding blocks: Mark run complete changes the completion flag, not duration, distance or block counts. Skipping a block must not offer that shortcut.
- Inspect Progress interval results and export: active times exclude pause, run-only totals exclude walks. Manual treadmill correction has estimated source labels. Missing distance is unavailable, not a fake measured zero.
- Long clip cut by automatic final boundary counts once; pause/resume/replay do not count as cutoffs.
- With heart-rate permission denied/no sample source: exports have null heart-rate fields and run still starts when workout write access is allowed. Actual samples, if supplied, should appear.
- Outdoor GPS elevation estimate remains null without usable altitude; pause/gap resets must not create elevation jumps.
- Import/reimport a plan with stable ids and 08:20 plannedStartTime: no duplicates, goal merge correct, time visible in Today/Plan. Existing packages without new fields still import.
- Export request/history/plan with no goal: explicit null. Request contains both schemas, history is version-2 envelope, coaching exports contain no route coordinates.
- Open existing history/audio/plan; save/relaunch and check old records remain. Old split/heart-rate/cutoff fields remain null.
