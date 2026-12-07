# Coach Oli 0.12.1 (20): Olivia’s Dec 5 copy/asset pass

Applied the supplied inventory replacement plan and copy bank. All legacy Olivia* image sets, unused OliviaHero and legacy expression-name table are removed. Approved avatar, Departure, NextStation, Recovery, Climb and icons remain. Audio library heading is “Guidance audio”.

Phone active run has one session progress bar. Countdown, Next line and block position remain. Watch has no Coach Oli navigation title/header or active-row avatar; status is first, and total-session progress, real BPM and controls remain.

Finish no longer uses cycling artwork. MomentFinish.imageset is reserved for the supplied moment-finish.jpg. With no supplied photo, there is no replacement photo or empty framed placeholder; the screen uses its normal dark background. Upon delivery, place the approved image there and add its filename to Contents.json. Rendering uses scaledToFit at 9:16 so it does not crop her head or feet. Climb remains for milestones; non-milestone imported messages requesting Climb use the finish slot instead. No image generation was performed.

Finish copy gives partial status precedence, then explicit Book N labels, then recorded GPS gain strictly greater than 50m, then actual distance. If positive measured distance is unavailable, use actual recorded time rather than planned km. Watch uses the same completion/book/distance rules without elevation headlines. Book recognition is deliberately limited to explicit Book One/Two/etc or numeric Book N in the existing title: no book metadata exists in the unchanged contract, so an arbitrary session subtitle is not guessed to be a book. Explicit book titles beyond these labels can be added once the package conveys an unambiguous marker.

Templates rotate with persisted shuffle bags, separately by surface/category. Each is consumed once per bag, with no immediate boundary repeat where more than one template exists. The selection is cached per run and facts so rerenders/Watch refreshes do not rotate copy. Athlete history is untouched. A changed completion classification chooses its corresponding factual copy set.

Watch idle state is composed on the phone from next session and local scheduled date/time and sent in the existing message field. Existing wire schema and package/data contracts are unchanged. Runner preparation cue uses actual title, first block and its instruction; idle reset says no session scheduled. Today’s rare empty-note fallback uses targets, actual planned time and activity structure. Locked Today empty-state copy and all functional error/permission/import strings remain.

Effort, How did that feel?, Save above Discard, completion confirmation, GPS, Health, history and audio functionality remain. Dark-only, bundle IDs and Team VX97R2LJGS are preserved across all targets. Open Stride.xcodeproj and use the Stride scheme for normal phone operation. Install over the existing app; do not delete it.

Video integration is separate as specified in this bundle. No video flags or new data contracts were invented. Only the earlier first intro has been supplied; the missing finish photograph and remaining videos are not included or claimed completed.

## Validation

Python project/schema/archive/source-consistency checks pass. Six new Swift regression tests were added for copy rules and persistent bag mechanics. Native compilation, Swift test execution, physical installation, layout rendering, Watch control/HR and signing remain unverified: this Linux workspace has no Swift/Xcode. The Watch integrity issue is not claimed fixed. Run the native DEVICE_TEST_CHECKLIST.md checks on the Mac.
