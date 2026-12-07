# Coach Oli 0.13.0 (22): Watch heart-rate series → phone record

## Mechanism built

A hybrid of the permitted transfer fallback and Health workout insertion. The Watch reads each new most-recent heart-rate quantity directly from HKLiveWorkoutBuilder's data-collection callback, with HealthKit's measurement timestamp. It records a series independently of the displayed BPM property and the UI refresh timer. It does not read a single display number at finish, poll the display, interpolate values, query another workout or reconstruct missing values.

Important coverage limit: the live builder exposes its most recent quantity per callback, not every underlying HKQuantitySample object. A callback can coalesce sensor updates. This is a series of actual observed HealthKit quantities, with potentially partial coverage; it is NOT a claim to export the complete underlying sensor stream. The transport IDs are ours, not original Health sample UUIDs. The Watch retains its live BPM column unchanged.

The series is persisted in a Watch outbox and submitted in <=100-measurement batches via durable WatchConnectivity transferUserInfo, with an immediate-message fast path while reachable. Errors retain/requeue batches; duplicate delivery is expected. A final capture marker flushes remaining measurements, but does not claim all batches have reached the phone. Both apps need build 22.

The phone matches a stable run-record UUID plus session UUID. That run identity is now fixed at Start and preserved in recovery checkpoints, rather than regenerated for each checkpoint. Each accepted reading is deduplicated by measurement ID and timestamp, sorted, and restricted to the PHONE'S active windows [start, end). Paused, pre-run, post-run and malformed readings do not enter the aggregate. Automatic-completion overshoot is capped to the timeline's actual active duration. Active windows and series use subsecond Unix timestamps in these new internal structures, preserving boundaries through the legacy whole-second JSON date codec.

Aggregate = arithmetic mean and maximum of received, valid active-window quantities. Partial coverage counts; no time weighting, interpolation, inferred pulse or borrowed ambient readings. The record retains up to 20,000 measurements. Coaching exports include count and aggregate, not the raw series or internal active windows. Existing session/plan/review import contracts remain unchanged. No-sample phone-only runs remain null with no_samples; old unknown diagnoses remain not_recorded.

## Health association and comparison

The iPhone remains the only saved Health workout owner. The Watch sensor workout is still discarded, avoiding duplicate workouts. At the athlete's Save with Apple Health enabled, the phone adds the accepted Watch series already received to its HKWorkoutBuilder as timestamped HR quantity samples, then finishes that same workout. Native phone HR collection is disabled so unrelated ambient readings are not mixed into this series. The phone requests Heart Rate sharing as well as reading alongside existing workout authorization; Settings provides the existing idle-only review action. No new prompt is fired from the live sensor callback.

If Health Rate write access is denied or builder insertion fails, app measurements are retained and the Health limitation is explicit. If Apple Health is not selected, the series stays local and no Health copy is created. Saving without Watch data stays null, never zero.

After saving, an HKStatisticsQuery scoped to THAT workout compares Health discrete-average/max against the phone arithmetic mean/max, tolerance 1 bpm. The actual queried numbers or inability to read them are recorded in heartRateHealthNote and private diagnostics. A difference is displayed/exported; it is not silently called a match. Health can weight discrete measurements differently; rounding can also differ. Read access remains private, so an empty query is not called permission denial.

Late batches can update the matching saved app record even while another run is active, but are not retrospectively appended to an already-finished Health workout in this release. The note explicitly reports the app's received count versus the count inserted in Health at Save, explaining that coverage difference. No other run can absorb a late batch. Saving while deliveries are pending can therefore cause a Health/app mismatch: the app/export reports it rather than silently equating the two. A future complete-series transport or workout mirroring could remove this limitation.

## Additive data fields

RunRecord's optional fields: heartRateSamples (local only), heartRateActiveWindows (local only), heartRateCaptureEnded (Watch reported capture ended, not transfer completeness), healthHeartRateSampleCount (number inserted into Health), heartRateHealthNote (actual comparison or explicit limitation). Coaching exports additionally give heartRateSampleCount, preserving existing average/max null behavior and heartRateStatus. History remains schemaVersion 2; coach requests remain schemaVersion 1/runMetricsVersion 2. No closed coach-review response schema was altered. Earlier records decode without the new optional keys.

## Run 14 acceptance — NOT EXECUTED

No Run 14 export or Apple Health result was supplied, and this environment is Linux. No physical iPhone/Watch, Swift or Xcode is available. Thus:

1. Outdoor Watch run with non-null export HR: PENDING device run, not claimed passed.
2. Same workout's Health average/max within 1 bpm or an explicit difference: PENDING device run. Runtime comparison and coverage explanations are implemented, not yet observed on device.
3. Phone-only null + no_samples: regression test added; physical check PENDING.

Nine Swift regression tests cover active-window boundaries, pause exclusion, duplicates, wrong run/session, partial series, late delivery, phone-only nulls, raw-series export omission, subsecond persistence and malformed batches. They are not executed because Swift is unavailable. Python project/contract/source/archive checks pass; those do not verify Swift types, HealthKit or WC delivery.

To audit Run 14: update BOTH targets, review Health access while idle, run outdoors with the Watch, include a pause/resume, end and allow pending measurements to arrive, save to Apple Health, then share a fresh stride-history.json or request-for-Olivia export. Check that run's heartRateSampleCount, average/max, heartRateHealthNote and the same saved workout in Health. The export must be regenerated after late deliveries to reflect them. Also run a short phone-only session. Do not delete the app or its data.

## Release identity and unrelated work

Team VX97R2LJGS and bundle IDs retained. Dark mode only. One in-run progress bar, no Watch title bar, finish-photo slot still empty and no cycling fallback. Video delivery decision remains bundled phone assets, <=3 MB each and up to about 13s; playback is a separate track. The Watch signing-integrity problem is not claimed fixed.
