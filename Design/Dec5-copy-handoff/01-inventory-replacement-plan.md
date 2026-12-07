# Coach Oli — Inventory Replacement Plan (1:1)
Prepared by Olivia, Dec 5, 2026, from Codex's "Coach Oli 0.12.0 (19): inventory before changes". Every inventoried filler item gets exactly one disposition: KEEP (already ours), REPLACE (with what), DATA-DRIVEN (rule from Decision 2), or DELETE. Decisions referenced are in `coach-oli-design-decisions-dec5.md`.

## Images

### Keep — supplied by us, already correct
- `CoachOliviaAvatar.imageset/olivia-avatar.jpg` (iPhone + Watch): our avatar, used on Today/header/notes, active cue, summary, messages, Watch. Keep everywhere it is used.
- `MomentDeparture`, `MomentNextStation`, `MomentRecovery`: our approved assets, correct surfaces. Keep.
- App icons (`Design/OliviaIcon-master.png`, both AppIcon sets): out of scope for the filler pass. Keep.

### Replace — one real gap
- `MomentClimb` as the **finish-screen background for every run** (RunScreen.swift): WRONG per Decision 1 (cycling kit, helmet, bike, on a running finish screen).
  - Replacement: a new running-kit finish image, **Brief E — The Finish** (`brief-e-the-finish.md`, same kit as Brief B, Central Park, post-run hands-on-hips grin). It becomes the finish photo AND the poster/fallback for the celebration videos (Decision 5).
  - `MomentClimb` itself is NOT deleted: it stays as the **goal-milestone** artwork (its other current use, imported message/goal milestone), which is what the locked Moments spec always intended. Ordinary finish ≠ milestone.

### Delete — legacy filler set, no rendering references (per the inventory itself)
All `Olivia*.imageset` legacy assets with no direct rendering reference: `OliviaAvatar.png`, `OliviaCelebration.jpg`, `OliviaEncouraging.jpg`, `OliviaFocused.jpg`, `OliviaOutdoor.jpg`, `OliviaPortrait.png`, `OliviaRecovery.jpg`, `OliviaTreadmill.jpg`, `OliviaWelcome.jpg` (both iPhone and Watch catalogs), plus the unused `OliviaHero` component and the `OliviaTheme` name table that references them. These are the previous filler generation; nothing renders them, so deletion changes nothing on screen and ends the two-generations-of-Olivia problem in the bundle.

## Copy

### Data-driven (Decision 2 rule) — replace hardcoded headlines
- Finish headline `You climbed.` / `You showed up.` (RunScreen.swift:194): replace with the data rule, in order: (1) book runs → the book ("Book Two, banked."); (2) elevation gain > 50 m → "You climbed." allowed; (3) default → distance first ("4.08 km. True ones."). The longest-run line already keys off actual distance; keep.
- Watch summary `You showed up.` / `One run closer.`: same data rule as the finish headline (distance or book; no elevation line on Watch).
- Watch idle `Ready when you are.`: replace with state: next session's short label when one is scheduled (e.g. "Run 13 · tomorrow 08:20"), else "Rest day."
- SessionRunner initial/reset cue `Ready when you are` (SessionRunner.swift:23, 325): replace with the session's own title + first block instruction, which the runner already has. A cue should say something true about THIS run.
- Today notes fallback `Ready when you are.` (when session.notes is empty): replace with a composed line from session data (title + planned start + first phase), same principle. Note: Olivia's packages always carry notes, so this fallback should be rare; it still must not be filler.

### Keep — state copy, not filler
- Empty state: `No session scheduled.` / `Your next session will appear here when Olivia sends it.` — this is our locked Today-spec copy. Keep verbatim.
- `How did that feel?`, the effort stepper, Save above Discard (Decision 2, explicit keep).
- Goal lines in DashboardData (`Your goal week is here.`, "N days to your goal."): already data-driven. Keep.
- `Rest day. Room to recover.`: state-describing. Keep.
- All error, permission, validation and import messages (CoachMedia, SessionPackage, WatchProtocol, importers): functional copy, not filler. Keep; not part of this pass.
- Live Activity strings (`COACH OLI · OLIVIA`, interval/percent formats): data-driven. Keep.

### Replace — one branding line
- Audio library header `Your voice. Your rhythm.` (AudioAndAgentViews.swift:15): generic branding filler on a functional screen. Replace with the functional label "Guidance audio" (the screen's own language everywhere else). Low stakes, one line.

## What Codex does with this
1. Delete the legacy `Olivia*` set and the unused hero component.
2. Rewire the finish screen: background = new finish asset (delivered as `moment-finish.jpg` once Brief E is rolled and gate-passed); MomentClimb restricted to milestone use.
3. Implement the headline data rule in the three places listed (finish, Watch summary, Watch idle / runner cue / Today fallback as specified).
4. One-line copy swap: "Guidance audio".
Nothing else in the inventory changes. The intro video (intro-final.mp4, variant 1 of 5) and the remaining 9 clips are tracked separately under Decision 5.
