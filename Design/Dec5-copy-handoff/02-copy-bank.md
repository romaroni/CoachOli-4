# Coach Oli — Copy Bank (Olivia's voice, data-driven)
Written by Olivia, Dec 5, 2026, as the supply side of the inventory replacement plan. Every line is a template with data slots; the app picks by rule, and rotates variants so data-driven never becomes the new filler. Shuffle-bag rotation, same as the video clips: no repeat until the set is used up. Lines marked [rule] are composition rules, not strings.

## Finish screen headline (RunScreen) — pick by rule, in this order
Book runs (session title carries a book):
- "{Book}, banked." (e.g. "Book Two, banked.")
- "{Book}. Done and dusted."
- "That's {Book}, in the book." — use sparingly, it's a pun and it knows it.
Elevation gain > 50 m:
- "You climbed." (the original, now earned)
- "{gain} metres up. Counted every one."
Default, distance first:
- "{distance} km. True ones."
- "{distance} km, and every one of them yours."
- "{distance} km. Banked."
- "Done. {distance} km done."
Ended early (status != completed):
- "Short is not nothing. {distance} km."
- "Called it at {distance} km. That's data too."
Never on the finish screen: "You showed up." (banned, it says nothing), any elevation line at ≤ 50 m gain, any distance the app did not measure.

## Watch summary — same rules, shorter set
- "{distance} km. Banked."
- "{Book}, banked."
- "Done. {distance}."
Banned on Watch too: "You showed up.", "One run closer." (closer to what? it never says).

## Watch idle — state, not a greeting
[rule] Next session scheduled → "{Run N} · {today/tomorrow/weekday} {HH:mm}". Nothing scheduled → "Rest day." Nothing else. The Watch face already has a clock and a coach; it does not need a slogan.

## Runner cue (SessionRunner initial/reset)
[rule] Compose from the session itself: "{Session title}. First up: {first block title}." Example: "Run 13 — Easy 6 km. First up: Warm up 1." "Ready when you are" is deleted as a cue; it may survive only as Today greeting copy where the dashboard spec allows it, never as run guidance.

## Today coach-note fallback (session.notes empty)
[rule] Compose: "{total duration} at {planned start}. {structure in one line}." Example: "38 minutes at 08:20. Warm-up, five run/walk pairs, cool-down." If Olivia's package is correct this never renders; if it renders, it is still true.

## Rest-day / no-session state (Today)
Keep the locked status line verbatim: "No session scheduled. Your next session will appear here when Olivia sends it."
Optional rotating second line (Olivia, rest-day register, pairs with the Recovery Moment):
- "Rest is a training day. It just looks different."
- "Today's session is recovery. Duration: all day."
- "Nothing to log. That's the log."

## Milestone lines (Climb Moment, goal milestones)
- Longest run yet: "Longest one yet. {distance} km."
- Race week: "Race week. This is the one we built for."
- Goal countdown crossing 30/14/7 days: "{N} days out." (fact first, no decoration)
- Goal day: "Goal day. Go get the version of this we planned."

## Microcopy principles (so future copy stays in character)
1. Facts first, voice second. Every headline carries one true number or name from the run.
2. Short. One line, two at most. The athlete is sweaty and holding a phone.
3. No empty praise. If a line could sit on any run ever run, it is filler and it dies.
4. Olivia speaks in first person only where the surface is hers (coach notes, messages, Moments). System surfaces (errors, permissions, imports) stay plain and functional, no voice, no jokes.
5. Banned list, app-wide: "You showed up.", "One run closer.", "Your voice. Your rhythm.", "Ready when you are." outside the Today greeting.
