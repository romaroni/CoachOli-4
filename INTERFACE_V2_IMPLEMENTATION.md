# Interface v2 — Stride 0.10.0 (14)

Implemented against the supplied stride-interface-spec-v2.md. Its referenced v1 run-screen specification was not supplied; the run screen follows the details present in v2 rather than claiming an exact v1 reproduction.

- Four tabs: Today, Plan, Progress, Olivia. Audio is no longer a tab.
- Today: 108pt photo banner (40% of the old 268pt image), left-aligned heading, upcoming session and aggregated activity-bout stations, red Start run action pinned with a bottom safe-area inset.
- Tab content: shared clearance of measured UIKit tab-bar height +16pt; 64pt initial fallback when UIKit measurement is unavailable. Full-screen run view opts out of tab clearance. Native overlap/layout must be verified on iOS 26 floating tab bars and different devices/text sizes.
- Settings is under Today's gear. From Olivia unifies session/plan/review imports and coach request/history/plan sharing. Music ducking is in Settings. Developer explanations and Watch installation instructions are under Help & diagnostics.
- Session detail owns its audio list and previews. Settings Audio files is maintenance for unassigned clips, not another per-run list. Existing audio data is retained, not deleted. Editing interval assignments still uses Edit session.
- A saved run (including an ended-early run) is shown in Progress rather than repeated as a scheduled Plan/Today row. Records and planned sessions remain stored; this is a presentation filter. Watch's upcoming-run selector uses the same filter.
- Calendar marks completed dates black and scheduled dates red; today's rest marker is open. Ended-early dates use an open black dot instead of falsely declaring completion. Selected day has square highlighting. The week strip replaces All scheduled sessions.
- Progress retains actual saved totals/book titles and replaces the bar chart with a horizontal season line. Run stations come only from saved history: missing Runs 1/2 are not fabricated. The four NYRR 2027 race dates come explicitly from this supplied brief. Dates alone never establish completion; the app goal joins its matching race station or appears separately.
- Olivia tab contains the app goal, imported objectives/latest summary/run assessments, and reflections taken from saved run notes. No goals, objectives or reflection answers are invented. Detailed app-feedback entries remain accessible under From Olivia.
- White field, black ink, red route accent, system sans type and square 0–3pt surfaces. Photo appears only in Today's banner (app icon and unused retained assets are unchanged). Compact Watch layout and Live Activity adopt the red route palette; no Watch portraits consume stats space.
- Run screen: black station sign with current activity, red bullet, Run Now/Walk Now, next station and remaining time/distance, existing fixed progress and controls. Whole-session pace is explicitly labeled; no target pace or GPS crossing countdown is invented.

The old workout engine, audio engine, HealthKit service, heart-rate monitor and persisted model formats were compared against the pre-interface backup and are unchanged. The existing local data remains on device if the bundle identifier/team remain the same and you install over the app. No tests establish actual rendering here.

## Native verification pending

Build all three targets and run swift test on Mac. Check Today on the athlete's physical iPhone with standard and larger text: the photo, Up Next line and Start button must remain readable; Start stays above the tab bar. Scroll every tab to its last row and check all bottom content. Rotate/use a different phone to exercise tab-bar measurement fallback. Check active-run return bar, full-screen run, nested navigation back buttons, import previews, single file picker routing, cancellations, previewing session audio, and Settings music control.

Verify that completed/ended-early sessions move out of Plan without being deleted; black/red/open calendar states match real history, and future race dates are not marked complete. Check a dense-cue plan: consecutive fragments count as one activity bout. Open Olivia with no review/goal/notes and with a full review. Verify no missing-history runs or coached statistics are manufactured.

Native compilation, UI rendering, tab-bar behavior and Watch fit remain unverified in this Linux environment. Existing Watch installation diagnostics and heart-rate limitations remain documented in their respective guides; this UI release is not a new claim that those device issues are resolved.
