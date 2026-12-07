# Stride session ZIP — version 1

Muse has no direct integration. It generates one self-contained `.zip` per
training session; the user imports it in **Stride → Muse → Import session ZIP**.
This is the authoritative interchange contract. No API, credentials or server.

## Layout

```text
easy-run-2026-12-01.zip
├── session.json
└── audio/
    ├── warmup.mp3
    ├── run.mp3
    └── cooldown.mp3
```

`session.json` must be at the ZIP root, not inside an extra enclosing folder.
The archive filename is descriptive only; IDs inside the manifest determine
identity. An optional README.txt may be included. Never include API keys,
scripts, application binaries, remote audio URLs or executable instructions.

Use regular ZIP compression (store or deflate). No password/encryption, ZIP64,
split archives, symbolic links or path traversal. Paths must be ASCII using only
letters, digits, `-`, `_`, `.`, `/`, with no empty interior components, `.` or
`..`. Keep paths under 240 bytes. Limits: 200 MB compressed ZIP, 300 MB expanded,
100 entries, 100 MB per file, 256 KB manifest, 80 audio files, 200 intervals.

## Manifest

See [the complete example](Examples/session.json) and
[JSON Schema](Examples/session.schema.json). Essential shape:

```json
{
  "schemaVersion": 1,
  "packageType": "stride.session",
  "packageID": "a447f7c8-6220-4567-a68a-52f4fc726c90",
  "session": {
    "id": "d4b153b2-d573-4233-8497-802362235793",
    "title": "Easy run",
    "scheduledDate": "2026-12-01T12:00:00-05:00",
    "environment": "outdoor",
    "notes": "Example date and session. Personalize and reschedule before use.",
    "blocks": [
      {
        "id": "33e7b4c1-1076-48d2-b245-434ea424619a",
        "title": "Warm up",
        "durationSeconds": 300,
        "instruction": "Start comfortably.",
        "audioID": "f2578729-f72b-403d-a243-c62ad401f33a"
      }
    ]
  },
  "audio": [
    {
      "id": "f2578729-f72b-403d-a243-c62ad401f33a",
      "name": "Warm-up guidance",
      "path": "audio/warmup.mp3"
    }
  ]
}
```

The excerpt above is structurally complete but only becomes importable when its
real `audio/warmup.mp3` is included. The provided example ZIP includes a clearly
labelled gentle sample chime instead of pretending to contain the user's voice.

## Field rules

| Field | Meaning |
| --- | --- |
| schemaVersion | Integer `1`. |
| packageType | Exactly `stride.session`. |
| packageID | UUID for this generated package/revision. |
| session.id | Stable session UUID. Keep it when revising that scheduled session. A matching ID replaces the scheduled session after preview; history is preserved. Use a new UUID for a different run. |
| session.title | Nonempty session name. |
| session.scheduledDate | Full ISO 8601 timestamp with seconds and timezone, no fractional seconds. Use noon on the intended training date in the user's timezone to avoid accidental day shifts. |
| session.environment | Exactly `outdoor` or `treadmill`. |
| session.notes | String; use `""` if none. Can explain purpose and coaching context. |
| session.blocks | Ordered, nonempty interval list. UUIDs must be unique within the session. |
| block.id | UUID, unique within this session. |
| block.title | Nonempty label such as Warm up, Run or Recovery. |
| block.durationSeconds | Number between 5 and 86,400. Use this OR distanceMeters, never both. Omit the unused key. |
| block.distanceMeters | Number between 10 and 100,000. Use this OR durationSeconds. Omit the unused key. |
| block.instruction | String displayed during this interval; use `""` if none. It is not automatically synthesized into speech. |
| block.audioID | Optional UUID matching an entry in this package's audio list; omit or use null for no audio. |
| audio | Array, required even if empty. IDs and paths must be unique. |
| audio.id | UUID referenced by blocks. A clip can be reused by multiple blocks. |
| audio.name | Human-readable clip name shown in the library. |
| audio.path | Relative path under `audio/` to an included, playable MP3, M4A, WAV, CAF, AIFF or AIF file. Use lowercase extensions. |

Total timed duration of a session must not exceed 24 hours. This is a technical
import bound, not a suggested workout length. Individual fitness decisions and
training plans remain with the user's coach/agent.

Distance on a treadmill is estimated from phone motion or manually entered from
the treadmill display. A stationary phone will not provide reliable motion
distance. Prefer timed treadmill intervals unless the user expects to enter
distance totals manually.

## Playback semantics

- Every block begins when its duration/distance predecessor completes, or the
  user explicitly skips to it. Blocks run sequentially; intervals are not
  scheduled using multiple independent wall-clock timestamps.
- At block start, the assigned audio plays **from the beginning**. Reusing an
  audioID replays the same clip. To give different instructions, include different
  clips and IDs.
- A clip plays to its end unless the user pauses/ends/skips, or the next block
  begins. A clip longer than its interval may be cut off. Assign audio lengths
  accordingly. For a single continuous premade guided run, use one block spanning
  the whole recording instead of shorter blocks that would cut it off.
- Spotify continues separately on the iPhone. Music is ducked while guidance is
  active, including any silence inside a track, then restored at clip completion.
  Prefer short, separate voice cues to long silent tracks if music should regain
  full volume between instructions.
- Pausing releases the audio session and remembers the current clip position.
  Resuming continues from that position; Replay cue explicitly restarts it.
- After a large background delay, the runner advances to the appropriate current
  interval and skips stale audio rather than replaying a burst of old clips.
- The importer remaps package audio IDs into fresh internal library IDs. Use the
  original, self-contained package IDs when revising the package; do not depend
  on imported library UUIDs remaining the same.

## Revisions, review and failure

Imports show a preview with date, environment, intervals, instructions and real
audio durations. Nothing is added until Import is tapped. Scheduled sessions with
the same session.id are replaced; run history and unrelated plans stay intact.
Active sessions retain their original snapshot. Reimporting/revising may leave
older clips in the library; users may remove unused clips manually.

The app validates ZIP structure, paths, limits and CRC; decodes and validates the
manifest; checks all referenced files exist; and checks audio is playable. It
stages files under generated names, then commits media and calendar changes
together. If importing fails, newly copied assets are rolled back.

## Planning toward a goal

Set the training goal/target date in Stride, then give Muse the exported current
plan plus history and the desired training availability. Muse can reason over the
whole schedule, but emits one ZIP for each scheduled session. The user imports
each ZIP. A goal is not silently overwritten by an individual session package.
Planning days and recovery are represented by the dates of session packages;
unscheduled calendar days have no session.

## Feedback loop

After running, the user saves a summary locally. In the Muse tab they export and
share history JSON. The array contains:

`id`, `sessionID`, `title`, `startedAt`, `endedAt`, `environment`,
`elapsedSeconds`, `distanceMeters`, `completedBlocks`, `skippedBlocks`,
`plannedBlocks`, `finished`, `effort` (1–10), `notes`, `healthSaved`.

`finished` means all planned blocks were reached without manual skips. Partial or
interrupted runs are preserved with `finished: false`. Elapsed time excludes
pauses. Distance is an estimate and may be manually corrected on a treadmill.
No raw GPS coordinates or audio bytes are included in the history export.
Muse should use sessionID to connect results to its planned session.

## Validation

```sh
python3 Scripts/validate.py
swift test
```

The Python validator uses the JSON Schema for supplied example packages and
checks the generated project/configuration and ZIP fixtures. `swift test`
executes the actual Swift scheduler, validation and ZIP-reader tests on a Mac
with Xcode's Swift toolchain (or a compatible Linux Swift toolchain and zlib).

### Optional additions in Stride 0.7

session.plannedStartTime accepts local 24-hour HH:mm (for example 08:20), independent of the noon scheduledDate convention. It appears in Today/Plan and is editable; it does not schedule a notification. Each block may include activity (run, walk, warmup, cooldown, other). Explicit activity is recommended for running-only totals and generic cue titles. Both are optional; existing packages remain valid. See PLAN_IMPORT_SPEC.md and RUN_METRICS_SPEC.md.


## Coach Oli 0.12.0 optional media additions

The app is now branded Coach Oli. Keep all `stride.*` package types, schema versions and existing export filenames unchanged. Use the supplied current JSON schemas.

Each block may include `phase`: `warmup`, `main`, or `cooldown`. If absent, the app infers the phase from the existing activity. This does not change targets or timing.

A session may include `briefingAudio`, the filename or `audio/` path of a real file listed in the package audio array. Import maps it to a private library ID. Do not invent an internal briefingAudioID. The briefing is optional and playable on Today before starting. Mandatory interval guidance preempts it; never depend on a whole briefing playing after Start. Old packages without these fields remain valid.

Later rest-day notes, recaps and milestones use the separate `stride.coach-message` ZIP contract in COACH_MESSAGE_SPEC.md and Examples/coach-message.schema.json. Recaps must reference a real exported runID and actual exported metrics; never invent measurements. The demo message is an example, not the athlete’s coaching. Optional audio must be an actual included file. If unavailable, provide honest text without claiming generated audio.
