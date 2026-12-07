# Coaching metrics, Stride 0.7.0 (11)

Review requests retain schemaVersion 1 and add runMetricsVersion:2, planSchemaJSON and planImportBehavior. goal is always present: null means unset. responseSchemaJSON remains the coach review response contract, unchanged.

History export now uses a versioned object: {schemaVersion:2, goal:null|TrainingGoal, runs:[RunRecord]}. It replaces the former bare run array. Plan exports also always emit goal. Audio index and saved coach-review exports are separate document types.

New run fields (explicit null in coaching exports when unavailable):
- blocks: array of id, title, activity, completed, skipped, elapsedSeconds, optional distanceMeters and distanceSource. Unvisited blocks are present with zero elapsed, completed:false, skipped:false and unavailable distance. Skipped blocks retain their actual partial metrics.
- runBlockElapsedSeconds and runBlockDistanceMeters: totals of activity=run blocks only. Ambiguous legacy titles are other, not silently counted as runs. Set activity explicitly in packages. No run blocks => null. Any visited running block lacking distance => running distance null. Untouched blocks do not invalidate totals.
- heartRateAverageBPM, heartRateMaxBPM: live workout-builder statistics when samples are provided and authorized. Saving a Health workout does not establish that heart rate was measured. The remote Watch companion does not independently capture/stream heart rate. No samples => null.
- elevationGainMeters: outdoor GPS estimate, accepted route fixes only, vertical accuracy 0–10m, positive changes exceeding a 3m anchor threshold. Anchor resets on pause or GPS gaps. Not barometric/terrain-corrected elevation. Indoor/no usable altitude => null.
- audioClipsCutOff: unfinished guidance stopped at an interval boundary, skip, or end. Pause/resume and replay do not count. Clips already at their end do not count. Old runs => null.
- completionReason: runner_confirmed_final_cooldown when the runner explicitly confirms completion. Actual elapsed, distance, and interval completion counts are not fabricated or changed.

Block distance and distance-boundary time are estimates interpolated between updates. Sources identify gps_interpolated, motion_interpolated, manual_total_correction_interpolated, or mixed_interpolated when sources change within an interval. Manual total corrections allocate to the block(s) at update time, not retrospectively to earlier blocks. Pause time is excluded. Timed plan completion caps active time at the final boundary rather than including delayed timer overshoot. Whole-session distance remains the accepted measured/corrected total, so final overshoot can differ from summed block distance.

Older saved runs decode without new fields. New measurements cannot be reconstructed from old summary totals. No old routes, heart rate, splits, or cutoffs are invented. Coaching exports exclude GPS route coordinates as before.

Completion: reaching the final cool-down with every preceding interval completed and no skips exposes Mark run complete in the summary. History offers confirmation for such runs against the current saved plan; confirm only when that plan still represents the run. It never automatically reclassifies a partial workout. Run 3 can be corrected this way if its original plan is still saved.


0.10.3 adds reportedRuns in history/request exports: manually reported earlier runs, separate from measured runs. Fields: id, optional sessionID, title, date, status completed/endedEarly, nullable elapsedSeconds/distanceMeters/effort, notes, source:manually_reported. They contain no route or block/sensor measurements. Never infer missing metrics from scheduled targets.


## 0.12.2 (21): optional heartRateStatus diagnostic

History remains schemaVersion 2, requests remain schemaVersion 1/runMetricsVersion 2. The per-run stored RunRecord is additive Codable with optional fields, and there is no closed JSON schema for measured runs. The strict coach-review *response* schema is separate and is not changed. This release documents and emits optional per-run heartRateStatus in coaching exports; no measurement/null meanings change.

- recorded: usable actual builder HR exists.
- no_samples: this new run's phone workout builder supplied no HR. Watch-only display readings are not transmitted, and HealthKit read authorization is private. This status does not assert why a Watch was not worn or a permission was denied.
- not_recorded: an older run has no HR values and no recorded diagnostic reason. Historical causes are unknown, not reconstructed.
- permission_missing: reserved for an explicitly known required authorization denial. Never infer HR read denial from an empty query or authorizationStatus(for:), which concerns sharing. The current collection path does not emit this value for read permission.

An older stored run need not have the field. Coaching exports resolve recorded from real values, otherwise use the recorded reason or not_recorded. Both HR metrics remain null when unavailable. No zero, inferred pulse, retrospective Watch data or estimated HR is added.

The Watch independently reads live HR for its display and always discards its sensor workout. It does not stream samples to the phone or save them as part of the phone workout. Therefore a Watch BPM display is not evidence of phone-saved HR. The phone's builder is the only current metric source. Fixing Watch-to-phone acquisition requires a subsequent transport/mirroring implementation and device validation.


## 0.13.0 (22): Watch measurement-series transport

See HEART_RATE_STREAM.md, which supersedes the display-only limitation above. Live builder measurements are transferred as a timestamped series and aggregated on the phone across its active windows. This is callback-level observed quantity coverage, not guaranteed every underlying sensor sample. Coaching exports include heartRateSampleCount, heartRateCaptureEnded (capture ended, not full delivery), healthHeartRateSampleCount and heartRateHealthNote. The raw series and internal active windows are stored locally but omitted from coaching exports. Late packets update matching saved records and may change aggregates; regenerate exports after delivery. Health receives the subset available at Save, with later coverage differences explicitly noted. Mean is arithmetic across actual accepted readings; no interpolation/time weighting. Existing null reasons remain.


## 0.14.0 (24): optional Health import history

App storage adds optional healthWorkouts, kept separate from native coached RunRecord history. History exports and review requests add healthWorkouts; requests add healthHistoryNotes. Response/session/plan schemas are unchanged, and existing schemaVersion/runMetricsVersion numbers remain. Each Health record includes its exact HKWorkout id, startedAt/endedAt, durationSeconds as reported by Health, nullable distanceMeters, activity running/walking, sourceName/sourceBundleIdentifier, recoveredCoachOli source-recognition flag, nullable userEntered, nullable heartRateAverageBPM/heartRateMaxBPM and heartRateNote. Unknown measurements are null, never zero or reconstructed. There are no invented session IDs, blocks, effort, reflections or completion claims. Native RunRecord adds optional healthWorkoutID for exact duplicate detection. Request questions explicitly ask for historical volume/frequency context with activities and source quality separated. No Health data uploads automatically.
