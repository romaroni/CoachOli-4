# Coach Oli 0.14.0 (24)

Apple Health read-only recovery/history added. Project/artifact/contract checks pass. Nine Swift regression tests are added but unexecuted because Swift/Xcode is unavailable. Native compilation, Health permissions, import of actual November/three-year history, UI performance and the user’s changed signing Team remain unverified. See APPLE_HEALTH_RECOVERY.md.

# Build 23 fix

Explicit HealthKit completion-handler bridge and explicit Watch Task captures address the two Xcode issues reported in the screenshot. Artifact checks pass; native build verification remains pending. See BUILD23_FIX.md.

# Coach Oli 0.13.0 (22)

Watch HR series transport and phone active-window aggregation implemented. Nine Swift regression tests added; unexecuted because Swift/Xcode are unavailable. Python artifact/contract/source checks pass. Physical Run 14, saved Health comparison, WC background/retry behavior and phone-only device acceptance are PENDING, not passed. See HEART_RATE_STREAM.md.

# Coach Oli 0.12.2 (21)

Adds honest optional heartRateStatus, Settings guidance and private per-workout diagnostics. Three Swift regression tests added, not executed because Swift/Xcode are unavailable. Physical HR acceptance and requested screenshots remain pending. No Watch HR transport was added.

# Coach Oli 0.12.1 (20)

Copy/asset-pass artifact checks pass; six additional Swift regression tests cover elevation thresholds, book/partial precedence, missing distance, persisted shuffle bags and idle/cue composition. Swift/Xcode are unavailable, so these tests and native builds remain unexecuted. See COPY_ASSET_PASS.md.

# Coach Oli 0.12.0 (19) validation

Current release: artifact/project/schema checks pass via `python Scripts/validate.py`. Checks cover version/signing consistency, source membership, schemas and backward-compatible optional fields, ZIP rejection fixtures, supplied assets, coach-message contracts and dark appearance metadata.

Ten new Swift regression tests were added. They have NOT run: `swift test` fails because Swift is unavailable. Native builds, installation, layout rendering, HealthKit, ActivityKit, audio interruptions and real phone/Watch operation remain unverified. Analytic screen-height checks are not rendered UI testing.

See COACH_OLI_RELEASE.md and DEVICE_TEST_CHECKLIST.md. The historical validation record follows; it is not evidence of native verification for this release.

---

# Stride 0.5 — GPS maps and Olivia review workflow

Implemented:

- Outdoor GPS route storage with timestamped points, accuracy/staleness bounds,
  monotonic sampling, speed/jump rejection and explicit segments for pauses or
  gaps over 20 seconds. The recorded route and outdoor distance share this filter.
- A 30,000-point limit with a partial-route flag; at most one accepted point every
  two seconds, with reduced stationary jitter sampling.
- MapKit route previews in summaries and saved runs, a full map, a live route
  screen with pause/resume, and explicit GPX export. Old runs without coordinates
  show a missing-route explanation; no historical route is invented.
- Optional route fields in RunRecord and an optional coachReview in AppData, so
  old history/checkpoints can decode without those new keys.
- Coaching exports omit raw GPS arrays; explicit GPX export includes them.
- A concrete manual request to Olivia/Muse, actual-plan/history request export,
  validated review-JSON preview/import, optional goal application, objectives on
  Today, per-run performance assessments and prioritized app feedback.
- No direct Muse messaging was sent: no such tool/integration is available.
  The user must forward the request/export and import or share her response.
- Existing session ZIP schema and Watch wire protocol remain unchanged. Phone
  and embedded Watch versions match at 0.5/build 5.

Executed:

- Generated and structurally validated both Xcode targets, schemes, shared bundle
  configuration, embed/dependency graph and 19 iPhone Swift source references.
- Existing schema/example/ZIP fixture checks passed, plus the new coach review
  schema/example and rejection of wrong report type/priority.
- Asset references, native configuration and final archive integrity checked.
- `swift test` attempted: unavailable (`swift: command not found`).

Not executed:

- Native Swift unit tests, Swift type checking, iOS/watchOS builds, MapKit rendering
  or device GPS/Watch tests. This Linux workspace has no Swift compiler or Xcode.
- Real Muse communication or assessment of the user's previous runs. Those live
  on the phone and have not been provided to this assistant.
- The previously declined 30–45 minute endurance test.

The new Swift tests exercise GPS distance/segments, rejected fixes, GPX XML,
old-data decoding, coordinate-free coaching exports and coach-review validation.
They are provided alongside the existing clock/ZIP and Watch protocol tests;
these actual Swift tests have NOT run here. Python checks are independent
artifact/contract checks, not proof that native behavior passes.

On the Mac:

```sh
swift test
xcodebuild -project Stride.xcodeproj -scheme Stride -sdk iphoneos CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Stride.xcodeproj -scheme StrideWatch -sdk watchos CODE_SIGNING_ALLOWED=NO build
```

Device checks for this release:

1. Install using the same bundle identifier/team; verify existing history loads.
2. Record a short outdoor walk/run. Pause, move while paused, resume, then save.
   Confirm the map shows distinct segments and does not count paused movement.
3. Open Progress → saved run → full map; inspect start/finish and export GPX.
4. Open an older run: confirm no fake route appears. Indoor runs have no GPS map.
5. Export history/request JSON: confirm there are no routeSegments/latitude/
   longitude point arrays, while effort/notes and run IDs remain.
6. Import a coach report; preview it, test the apply-goal toggle, and verify
   objectives, performance and app feedback. Unknown run IDs must be labelled.
7. Recheck paired Watch controls with the new phone build; raw routes are not
   copied into Watch snapshot messages.

Limits:

Maps use Apple basemap tiles; offline rendering depends on cached tiles. GPS
recording itself can operate without tiles. Routes exist only for recordings
made with this version. The Watch remains a phone-connected companion and does
not independently record Watch GPS/heart rate. Partial checkpoint recovery is
not full native HealthKit session restoration. Latest coach report replaces the
prior report; export a report if it must be retained.


Version 0.6 UI update: calendar marks days containing scheduled sessions, audio groups derive from interval audio assignments, and Plan/Progress/Olivia use inline navigation titles. Regenerated phone/Watch project and Python artifact/contract checks passed. Native compilation and UI interaction have not been verified in this Linux environment.

0.6.1: Olivia screen now exposes plan JSON import using the existing validated reader and PlanReview confirmation. Plan tab import wording clarified. Python artifact/contract checks passed; native build not available here.

0.6.2: replaced three competing fileImporter modifiers on Olivia with a single picker and explicit session/plan/review routing. Cancellation leaves data unchanged. Python artifact/contract checks pass. Native UI verification remains pending.

0.6.3: coach request embeds full response schema; review decoding identifies missing fields and wrong types; plan import redirects coach review files to review importer. Converted user review validated against JSON Schema and retains actual run IDs. Native Swift compilation/device checks unavailable.

0.6.4 (10): metadata generator fills display name, category, MARKETING_VERSION and CURRENT_PROJECT_VERSION for Debug/Release; plist versions resolve through those settings. Validator checks synchronization and required metadata. Python checks pass; native archive and App Store Connect validation not performed.

0.7.0 (11): implemented six Olivia feedback requests; added 10 Swift regression tests for timeline/metrics/export/legacy behavior. Python project/contract checks pass, including plan schema optional fields, invalid values and embedded schema parity. Attempted swift test: command not found. Native compile, Swift tests, HealthKit, audio, GPS and device interaction remain unverified here; see DEVICE_TEST_CHECKLIST.md.

0.8.0 (12): fixed overall progress bar and embedded ActivityKit/WidgetKit extension. Added five Swift progress regression tests (not executable here). Python checks pass for all source membership, shared attributes, extension embedding/signing metadata, phone capability/deep link, matching three-target versions and existing package contracts. Mac Watch diagnostic syntax checked with py_compile; cannot execute device/signature checks here. Physical Watch install remains unresolved; no claim that connectivity guards fix integrity verification.

0.9.0 (13): compact non-scrolling active Watch dashboard, authoritative optional sessionProgress snapshot, local discard-only Watch HealthKit heart-rate sensor and freshness policy. Two new Swift tests cover backwards-compatible snapshot decoding and stale/invalid readings. Python checks pass including Watch entitlement/purpose/background configuration and source membership. Native compilation/layout/simultaneous phone+Watch workouts/permissions/sensor readings not verified in Linux. See COMPACT_WATCH.md.

0.10.0 (14): interface v2 implemented with four-tab structure, measured/fallback bottom clearance, pinned Start, Settings/From Olivia/diagnostics, session-owned audio, state-aware Plan and season line, coaching/reflections tab, white-black-red theme and run station sign. Added two Swift presentation regression tests for cue-bout grouping and recorded-session filtering; not executed (swift command unavailable). Python project/contract checks pass. Compared old engine/services/models/Watch HR monitor unchanged. No native UI or compile verification. See INTERFACE_V2_IMPLEMENTATION.md.

0.10.1 (15): Mac signing helper derives actual TeamIdentifier from matching signed Stride app/team, persists shared DEVELOPMENT_TEAM. Isolated explicit-ID tests verify repeatability, backup and invalid-input nonmutation. Requested phone clinical/background and Watch background entitlements checked. Existing project contract checks pass. Mac auto-detection, Apple entitlement eligibility/provisioning and native signing not executable here.

0.10.2 (16): replaced six NavigationLink title/systemImage shorthand calls with explicit destination and Label closures, avoiding invalid overload selection or isActive string substitutions. Project/contract checks pass; native Swift compiler unavailable.

0.10.3 (17): Plan calendar uses value cells/stable month IDs rather than indexing recomputed arrays; Plan uses ScrollView; tab-bar probe suppresses repeated heights. Added manual earlier-run model/UI and separate exported reportedRuns, optional AppData migration. Five new Swift regression tests (unexecuted). Python artifact/contract checks pass. Supplied connection-invalidated log does not establish crash cause; native crash verification pending.
