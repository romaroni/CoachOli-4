# Coach Oli 0.14.0 (24): Apple Health recovery and history

## Use on the iPhone

1. Install over the existing app using the SAME bundle ID and signing Team as the installed app. Do not delete it again. This source still has the last supplied Team ID VX97R2LJGS; the Team for the user's switch to romaroni@mac.com has not been verified. Keep/select the current Team in Xcode before installing, and update Config.xcconfig if its ID differs.
2. Open Settings → Apple Health → Recover runs / import Health history. Progress also has the entry under Apple Health history.
3. Choose the date range (default: three years) and tap Review Apple Health workouts. Grant the read access you choose. An empty result cannot establish whether read permission was denied, because HealthKit keeps that private.
4. With Coach Oli / Stride sources only on, review the old Coach Oli workouts, including November runs if Health returns them. Turn it off to review older running and walking workouts from other sources.
5. Select individual entries or Select eligible workouts. Review the actual dates, duration, distance and source. The date range includes the whole selected first day. Exact Health UUID duplicates are disabled; possible overlaps with app runs or manually reported runs are flagged and are not selected automatically. They can be selected individually after review.
6. Tap Import N selected workouts. Associated-workout HR is read with up to four concurrent queries. No ambient time-range HR is borrowed. Queries that return no readable HR leave nulls and explain uncertainty. Import is atomic into local app storage. Leaving the screen cancels before commit; it does not remove Health data.
7. See recovered Coach Oli workouts in Progress; see all imported entries and monthly/recent trends in History and insights. Removing a local copy never deletes its Health original.
8. Prepare a NEW request in From Olivia after importing. The request and history export now include source-labelled healthWorkouts, separate from native runs and manually reported history. Share it explicitly with Olivia if desired; there is no automatic upload.

## What is and is not recovered

The Health workout UUID, dates, recorded duration, available distance, running/walking activity, source name/bundle, manual-entry flag and readable associated HR statistics are preserved. Known zero distance is different from unknown null distance. The duration is HKWorkout.duration as reported by Health; its interpretation depends on the original source, and it is not reconstructed from wall-clock times.

Health cannot restore the deleted app's plan/session IDs, interval targets/results, guidance/audio, reflections, effort or completion against a coached plan. These imports therefore use a separate HealthWorkoutRecord model, not fabricated RunRecords with invented effort or completed blocks. Source matching recognizes the current bundle or exact Coach Oli/CoachOli/Stride source names; it is not a claim that all similarly named third-party apps are Coach Oli. Historical Health entries can themselves have been manually entered; that flag is retained, not treated as sensor proof. Health routes, sleep, weight, medical records and other activities are not requested in this release.

Native runs saved to Health from this release retain the exact Health workout UUID for repeat-import detection. For older native runs without that ID, timestamp proximity is only a possible-overlap flag, not an automatic merge. Unknown distances/HR never become zero, estimates or measurements from another workout.

## History and analysis

Default scope is three years, changeable by date picker. Up to 10,000 running/walking workouts are previewed per query; status discloses this limit and the date range can be narrowed. Nothing is selected automatically on first load. HR queries only run for explicitly selected entries. Data is copied locally without Health writes, deletions, background sync or automatic external AI calls.

Insights separate running from walking; show workout count, known distance, recorded time and HR availability; summarize months containing available records; and compare the last 28 days with the previous 28. An absent month does not imply inactivity. Unknown distances are excluded from distance sums but counts/time remain. Main Progress totals include imported RUNNING workouts, not walking. The finish longest-distance check also considers imported running distances so a shorter new run is not celebrated as longest while a longer Health run is already known. Native run Health IDs prevent double-counting the exact same Health workout. Manually reported app history remains separately labelled. No cross-format running-pace, clinical, fitness or recovery conclusion is invented from volume totals.

Olivia's next explicit request can analyze longer-term volume/frequency using the new healthWorkouts array and healthHistoryNotes. Imported IDs are Health UUIDs, not recovered plan/session IDs. The existing closed coach-review response schema is unchanged.

## Compatibility and limits

AppData adds optional healthWorkouts; RunRecord adds optional healthWorkoutID. Older app data decodes without them. History stays schemaVersion 2; coach requests stay schemaVersion 1/runMetricsVersion 2, with additive source-labelled Health history. Existing session, plan and review import schemas remain unchanged. Dark-only appearance, display assets, Watch controls, HR stream and interval timing stay in place.

Artifact/project/contract checks pass. Nine Swift regression tests were added for null preservation, duplicate/overlap handling, source matching, activity-separated totals/insights, exports, old-data compatibility and invalid records. They have NOT executed because Swift/Xcode is unavailable. Native compilation, read permissions, actual recovery of the user's November 8 workouts, performance on the three-year dataset and installation on the switched signing account remain UNVERIFIED. No Health data was fetched from the user's phone in this workspace and no recovered result is claimed yet.
