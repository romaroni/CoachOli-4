# Plan stability and earlier history — 0.10.3 (17)

## Plan shutdown

The only supplied runtime message was “[S:1] Error received: Connection invalidated.” That is not a crash stack trace and does not establish a root cause. Source review found a potentially unstable calendar pattern: lazy cells used indices to subscript a separately recomputed month array. The month can change while cells are being reconciled. The updated calendar captures date values in CalendarDayCell structs with unique month-specific identities, and does not subscript a recomputed grid. Weekday values are also captured directly.

Plan now uses ScrollView/VStack rather than nested List/LazyVGrid content. The tab-bar height probe also suppresses repeated identical layout callbacks. Native crash resolution is not verified here; a real Xcode crash line/backtrace or .ips diagnostic is needed if the shutdown continues.

## Runs 1 and 2

Previous coach reports describe these as runs before Stride recorded workouts; the supplied exported histories do not contain their app-recorded run data. A scheduled session alone is not proof of a completed run and does not supply actual GPS/time/distance. This update does not fabricate such records.

In Progress choose Add earlier run. Select the existing Run 1 session, choose its actual result (the earlier coach report says it ended early), leave unknown time/distance blank, and save. Repeat for Run 2 (the earlier report says completed). These statements came from the earlier review, not measurements reconstructed by this app. You confirm the result while saving.

Manual entries display as manually reported in Progress, the season line and coach exports. They can link to an existing session, moving it out of the scheduled list. Completion markers reflect the saved reported status. No intervals, GPS route, heart-rate readings or other sensor data are invented. Unknown measurements are null; totals include only supplied measurements. Delete a manual entry from its detail screen if it is wrong. No measured run record is overwritten.

Data compatibility: AppData gains optional reportedHistory; missing means no manual entries. History/coach-request exports gain reportedRuns separate from measured runs, with source:manually_reported. Existing run records and schema versions remain unchanged. Future assessments can use the manual entry's actual id while distinguishing its evidence source.

## Checks

Project, embedding and existing contract checks pass in Python. Five Swift regression tests were added for stable calendar identities/month transitions, nullable manual metrics, legacy AppData and reported-session filtering, but cannot execute without Swift. On Mac run swift test, build all targets, tap Plan repeatedly, switch months (31/30/28/29-day months), select days/weeks, and inspect calendar markers. Verify existing sessions/history remain unchanged before adding earlier entries. Save/relaunch/manual delete/export should preserve null measurements and source labels.
