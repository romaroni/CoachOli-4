# Olivia coach review — version 1

This is a manual file exchange with Olivia/Muse, not a direct messaging API.
The assistant cannot read the user's phone history or contact Muse through the
available tools. Forward OLIVIA_REVIEW_REQUEST.md and the exported request file.

## Request from the app

In Stride → Muse, **Prepare request for Olivia** exports request-for-olivia.json:

- schemaVersion: 1
- packageType: stride.coach-review-request
- generatedAt: full ISO 8601 timestamp
- timezone: the phone's current timezone identifier
- goal: current goal (omitted/null if not set)
- sessions: the planned sessions, with interval targets/instructions and IDs
- runs: actual saved session summaries; routeSegments/routeTruncated are omitted
- questions: requested goal/objective, performance and app-feedback review

These are local records, not a report fetched from Muse. Explicitly share the
file with Olivia. Existing **Prepare history for Muse** exports summaries without
GPS coordinates as well. Notes are still included. The app does not send files
or messages automatically.

## Reply from Olivia

Return a JSON file, not a workout ZIP. Use **Examples/coach-review.schema.json**.
**Examples/olivia-review-example.json** is an intentionally empty, clearly
labelled example and contains no real athlete performance.

Required shape:

```json
{
  "schemaVersion": 1,
  "packageType": "stride.coach-review",
  "id": "a new report UUID",
  "createdAt": "2026-11-11T12:00:00Z",
  "coachName": "Olivia",
  "goal": null,
  "objectives": [],
  "performanceSummary": "A factual summary, or an explanation that data is missing.",
  "sessions": [],
  "appFeedback": []
}
```

Use real UUIDs; the prose placeholder above is not an importable literal ID.
Use full ISO dates with timezone and seconds, no fractional seconds.

The goal key may be omitted or null when unconfirmed. Optional goal, if confirmed:

```json
{"title":"user's confirmed goal","targetDate":"2027-01-01T12:00:00Z","distanceKM":5}
```

This is an example shape/date, not a recommendation or a claim about the user.
The imported goal must have a nonempty title and distance >0 to 1,000 km. On
preview, the user chooses whether to apply it. The report cannot silently
replace scheduled sessions or historical run results.

Each sessions entry contains `runID` (the saved run's id, not its sessionID) and
an `assessment` string. Preserve the IDs in the supplied history; do not invent
IDs if no history was provided. Multiple actual runs can share a planned
sessionID, but each saved run has its own id.

Each appFeedback entry contains `title`, `details`, and `priority` (high, medium
or low). Label whether it is an observed bug or a suggestion in the details;
include evidence and reproduction steps when actually available.

Limits: 2 MB JSON, 30 objectives (500 characters each), 500 unique run assessments
(5,000 characters each), 100 feedback entries (title 200, details 5,000), a
10,000-character performance summary and a 120-character coach name.

## Import/display

Use Stride → Muse → **Import Olivia's review JSON**. Review the contents first,
then Import. The latest report is saved locally and its objectives appear on
Today. Full goals, performance assessments and feedback are available in Muse.
Assessments linked to a known local run open that run's detail/map. Unknown IDs
are visibly labelled rather than attached to the wrong run. Only the latest
report is retained; export a report if earlier versions need to be kept.

Use **Prepare review to share** on the saved report to send app feedback back to
the app developer. No automatic implementation of instructions in a report occurs.
Workout ZIP schema version 1 and audio playback semantics remain unchanged.
