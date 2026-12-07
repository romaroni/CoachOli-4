# Stride — Interface Spec v2 (revised against actual screens, 2026-11-21)
Supersedes v1 where they conflict. Winner remains Vignelli, with one amendment.

## What the actual screens show (5 tabs, cream #EDE8DD + olive #5A6647, white rounded cards)

Strengths to keep:
- Today ("Ready when you are.") is the best screen: date, coach, Up Next Run 8.
  Olivia's photo IS the identity Piping had and pure Vignelli lacks.
- Plan calendar correctly shows Sat Nov 21 as today with NO session (travel day),
  Run 8 on Sun Nov 22.
- Progress totals are real: 19.0 km, 3:03:20, history Runs 3-7 with books.

## Amendment to v1: keep the photo, shrink it
Pure Vignelli scored Identity 7 for a reason, and the actual app proves it:
the coach photo is the product. Keep it on Today only, as a wide banner
cropped to ~40% of its current height, so Up Next + Start run fit above
the tab bar without scrolling. No photo on any other screen.

## Problems found in the actual screens (fix in this order)

1. TAB BAR HIDES CONTENT (systemic)
   Floating pill tab bar obscures: Today's Start run button (cut in screenshot),
   Plan's Run 2 row, Olivia tab's bottom text. Fix: content bottom inset =
   tab bar height + 16pt on every tab, Start run pinned above the tab bar.

2. DEVELOPER TEXT ON ATHLETE SCREENS (violates the 2026-11-14 rule:
   athlete-facing only, no production rules on his screens)
   Remove from UI entirely:
   - "Ask Muse to build a Stride session ZIP using the included specification"
   - "WATCH_INSTALL_DIAGNOSTICS.md in this download" + integrity/provisioning text
   - "No test tones are included"
   - "Music is lowered for the whole guidance file, including any silence in it"
   These belong in a Help/Diagnostics screen behind Settings, not on Olivia/Audio.

3. SAME RUNS, THREE TABS, THREE VERSIONS
   Runs 1-7 appear as: Plan (scheduled sessions), Audio (Runs 1-3, old 9-11 clip
   counts from the retired one-stream era), Progress (history, Runs 3-7).
   Fix: one run = one row = one place per state. Scheduled -> Plan.
   Completed -> Progress. Audio is not a tab: clips live INSIDE the session.
   Delete the Audio tab; its Spotify-ducking toggle moves to Settings.

4. OLIVIA TAB IS NOT OLIVIA
   It is Imports + Watch status + diagnostics. Rename the function, not the tab:
   merge Import ZIP, Import plan, and Prepare request for Olivia into ONE
   "From Olivia" import/manage screen under a gear on Today. The Olivia tab
   becomes the coach review: goal (5K, Mar 7 2027), the 12 athlete-facing
   objectives, latest review summary, reflection answers.

5. VIGNELLI LINE APPLIED PER SCREEN
   - TODAY: photo banner, then Up Next as the line: red line, stations for
     Warm-up / Run x4 / Walk breaks / Cool-down (aggregated, not 47 rows),
     Start run as the red full-width button.
   - PLAN: keep the calendar, but distinguish states Vignelli-style:
     filled black dot = completed, red dot = scheduled, open circle = today/rest.
     Currently every run day is the same olive dot, completed and future alike.
     Below the calendar, the week as a horizontal line beats "All scheduled
     sessions" duplicating Progress.
   - PROGRESS: replace the anonymous bar chart (bars have no run labels,
     y-axis 0-6 only) with the season line: stations = Runs 1-7 completed,
     next stations = Manhattan 10K Jan 31, Gridiron 4M Feb 7, BK 5K,
     Washington Heights 5K, goal Mar 7. Totals stay, as station header.
     History rows keep book titles (a strength no competitor has).
   - IN-RUN (not in screenshots, still the priority screen): v1 spec stands.
     Black station-sign band, pace bullet, Run Now, next station + countdown.

6. COLOR / TYPE MIGRATION
   Cream + olive is warm but low-contrast for outdoors (grey secondary text
   fails in sun on Progress/Audio rows). Migrate: white field, black ink,
   red line. Olive retires, or survives ONLY as the completed-station fill
   if red+olive clash is resolved — default: retire it.
   Type: one sans (SF Pro / Helvetica), weights only. Headlines keep the
   short sentence style ("Ready when you are.") — it is good copy, keep it
   in Vignelli bold, left-aligned on the grid.
   Card radius: from ~28pt blobs to 0-4pt. Vignelli is square; the current
   rounding is the single biggest visual difference between app and spec.

## Build order
1. Tab-bar inset + Start run visibility (bug, not design)
2. Strip developer text; move diagnostics behind Settings
3. Today: shrink photo banner, add Run 8 line/stations, red Start
4. Plan: three-state dots
5. Delete Audio tab; fold clips into sessions, toggle to Settings
6. Progress: season line to Mar 7 goal
7. Olivia tab -> coach review screen
8. In-run station sign
