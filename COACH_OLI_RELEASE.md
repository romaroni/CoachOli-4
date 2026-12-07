# Coach Oli 0.12.0 (19) — dark-only release

## Source and identity

Built from the user's uploaded Stride 16.zip, whose project generator identified version 0.10.3 (17), including their native Xcode edits. Original input remains unchanged in the source archive. DEVELOPMENT_TEAM VX97R2LJGS was preserved from that project's actual settings and centralized in Config.xcconfig for all three targets.

Only display branding changes to Coach Oli/COACH OLI. Stride.xcodeproj, target/executable names, bundle identifiers, stride://run URL scheme, stored-data filenames, packageType constants, schema versions and export names remain unchanged. Install over the existing phone app with the same Team to retain its private data; do not delete the installed app. The Olivia tab/review coachName remain Olivia. There is no app data in the source ZIP; existing data resides on the user's devices.

## Dark mode only

Phone forces dark appearance in SwiftUI and Info.plist. Watch remains dark. Live Activity/Lock Screen artwork uses dark surfaces and light foreground. There is no light variant or theme picker. Assets are the supplied approved JPEGs and avatar; no images or voice recordings were synthesized. Original approved icon image remains; its label is Coach Oli.

## Dashboard

Today renders next run, Monday–Sunday week strip, most recent completed recorded run, and a goal countdown only when a goal exists. Header, coach notes and empty state show Olivia's avatar. Session notes show two lines; if briefing audio is available, tap the note/avatar to listen. Dates say Today/Tomorrow/weekday and include actual date/local planned time. Future sessions keep a primary Start button, with date explicit. Timed targets never gain fictional distance from the title. Mixed targets show timed and distance components separately. Structure aggregates consecutive cue fragments into activity bouts and shows totals per activity.

Week progress matches scheduled session IDs against finished stored runs/reported completions; recorded kilometres use only completed measured runs whose actual start falls inside that Monday–Sunday week. Last run preserves actual interval counts, including a runner-confirmed final-cooldown completion with fewer measured completed blocks. Empty states retain week/goal/history zones and offer Import a session rather than authoring a run.

## Active run: no scrolling

Primary active view is a GeometryReader/fixed VStack with a height budget. Thin session progress, compact station band, flexible countdown and interval progress, a single next-station line, avatar/cue row and compact metrics are above pinned Pause and a 44-point compact Replay/Next/Route-or-Distance/End row. End confirmation remains. Route and full cue are sheets. Completion and optional details may scroll. VoiceOver gets full cue text; visual cue truncation never truncates the audio. Small-height typography is reduced; countdown can scale within its allocated space. Native height/large-text verification is required.

## Moments and media

- Departure appears immediately after starting, while normal workout preparation proceeds. Begin/show run dismisses it; it otherwise expires after 3 seconds. Run startup never awaits a media file. Optional briefing can play during preparation and is fully playable on Today before starting. A mandatory interval cue always preempts optional briefing audio; this is deliberate to preserve interval timing and avoid overlapping voices. No promise is made that an entire 15–25s briefing can play after Start when immediate mandatory guidance begins. To hear it fully, use the Today note before Start.
- Major phase changes only show Next Station, or Recovery when entering cooldown, for 3 seconds. Events come from the actual runner block boundary, independent of audio availability. Clock/GPS/intervals never pause for a Moment. Visual phase overlays do not receive touches; pinned controls stay above them. The canonical avatar/artwork is bundled.
- Completion uses Climb with actual recorded stats, effort/notes/save controls, an optional linked imported recap, and an honest longest-recorded-completed-run milestone (comparison is all stored completed measured runs, not an inferred training block). Existing partial/confirm-complete behavior is retained.
- Goal-week and round-day countdown milestones (90/60/30/14 days) are derived from the current goal; shown once per milestone key, with a persisted seen list, never a fake race result. Past unseen countdowns aren't replayed. Rest notes are imported coach messages and shown only in a real rest-day context.

Optional fields: TrainingBlock.phase=warmup/main/cooldown, default inferred from existing activity; PlannedSession.briefingAudio references a listed package audio path (audio/ prefix optional). Import resolves a private briefingAudioID. Old packages without either field work. No on-device synthesis, live AI or new automatic network connection.

Coach-message ZIP delivers later rest notes, recaps and milestones. See COACH_MESSAGE_SPEC.md. Updated coach request exports include coachMessageSchemaJSON along with existing review and plan schemas. No old contract was renamed.

## Validation and limits

Python artifact/JSON-schema/SafeZIP fixtures and new message rejection checks pass. Manifest optional-field tests and image/file/three-target Team/version/branding checks pass. Analytic active-layout budgets were checked down to a 504pt available height; this is not native rendering evidence. SessionTimeline source is identical to the uploaded version. Added 10 Swift regression tests for target math, weeks, phase inference, old decoding, media references, message availability and milestone repetition; swift test was attempted but Swift is not installed here.

Native Xcode compilation, iPhone/Watch installation, simultaneous Watch sensor behavior, HealthKit permissions, ActivityKit, Spotify coexistence, active-layout fit at all text sizes and media interruptions remain unverified in this Linux workspace. This release does not claim to resolve the separate Watch integrity/provisioning issue.
