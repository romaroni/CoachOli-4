# Olivia training plan import, version 1

Return a JSON file with schemaVersion:1, goal (null or a TrainingGoal), and sessions. See Examples/plan.schema.json, now included in the Muse kit and embedded in every review request as planSchemaJSON. responseSchemaJSON is the separate coach REVIEW contract.

Import merges by session id. Matching ids update existing scheduled sessions; other sessions remain. All recorded runs remain. Reimporting the same ids does not duplicate sessions. A non-null goal replaces the app goal; null preserves it. An active run retains its original plan snapshot. Audio IDs must refer to library audio; use a session ZIP to import new audio and its assignments.

Dates use ISO8601 without fractional seconds. scheduledDate defines the calendar day; continue the existing noon-on-training-date convention with an explicit local offset. Optional plannedStartTime is local 24-hour HH:mm, e.g. 08:20, interpreted in the phone's current calendar/time zone. It is displayed in Plan/Today and editable in the session editor. It does not schedule notifications. Travel follows the phone's local time, not a locked home time zone.

Each block may now supply activity: run, walk, warmup, cooldown, or other. Supply it explicitly, especially for generic cue names, to get reliable running-only totals. Older packages remain valid: Stride conservatively classifies block titles; ambiguous titles become other. This classification never changes interval timing or audio.

IDs must be unique within their arrays. Each block must have exactly one target: durationSeconds (5–86400) or distanceMeters (10–100000). Plans support at most 500 sessions; each session supports 1–200 blocks. Repeated audio IDs are allowed; repeated block IDs are not.


## Coach Oli 0.12.0 optional media additions

The app is now branded Coach Oli. Keep all `stride.*` package types, schema versions and existing export filenames unchanged. Use the supplied current JSON schemas.

Each block may include `phase`: `warmup`, `main`, or `cooldown`. If absent, the app infers the phase from the existing activity. This does not change targets or timing.

A session may include `briefingAudio`, the filename or `audio/` path of a real file listed in the package audio array. Import maps it to a private library ID. Do not invent an internal briefingAudioID. The briefing is optional and playable on Today before starting. Mandatory interval guidance preempts it; never depend on a whole briefing playing after Start. Old packages without these fields remain valid.

Later rest-day notes, recaps and milestones use the separate `stride.coach-message` ZIP contract in COACH_MESSAGE_SPEC.md and Examples/coach-message.schema.json. Recaps must reference a real exported runID and actual exported metrics; never invent measurements. The demo message is an example, not the athlete’s coaching. Optional audio must be an actual included file. If unavailable, provide honest text without claiming generated audio.
