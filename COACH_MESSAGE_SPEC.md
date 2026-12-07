# Coach Oli: coach-message ZIP v1

Branding is Coach Oli; the wire type is **stride.coach-message**. Existing stride.session / stride.coach-review / plan contracts remain valid.

Import under Today → gear → From Olivia → Import a coach message ZIP. ZIP root has message.json. Optional audio is inside audio/. Do not put an enclosing folder around the manifest. This is distinct from session.json workouts and review JSON.

See Examples/coach-message.schema.json and coach-message.json. Required envelope: schemaVersion:1, packageType:"stride.coach-message", packageID:UUID, message:object, audio:array (zero or one entry).

Message required fields: id:UUID, createdAt:ISO8601 seconds, title (1–200 characters), text (1–10000), kind (restDay/recap/milestone), moment (departure/nextStation/recovery/climb). Optional: runID, audioID, validFrom, expiresAt. Recap requires the actual id from an exported run. Never invent or guess it. Its linked run can be absent locally after a migration; preview warns, and no metrics are manufactured. Runtime availability starts at validFrom or createdAt and ends exclusively at expiresAt. Use validFrom/expiresAt to confine a rest note to a particular local day, with explicit offsets or converted UTC timestamps.

Audio entries use {id:UUID,name:string,path:"audio/note.mp3"}. message.audioID must match the entry. Supported formats match session packages: mp3/m4a/wav/caf/aiff/aif. Maximum one playable clip, at most 300 seconds. Archive/expanded bounds, safe-path checks, symlink/traversal/CRC protection and private-file staging are inherited from SafeZIP. Import remaps the clip to a fresh private library ID; source paths are never playback paths. Reimporting the same message id updates that message. At most 500 saved messages; manage/delete under From Olivia. Message deletion leaves the clip available for normal unassigned-audio maintenance.

Images are bundled app assets keyed by moment, never remote URLs or per-package images. No voice synthesis occurs on device. Olivia supplies prerecorded production voice; no file means a silent text/image Moment. There is no automatic network send. Rest-day notes appear only on a day without a planned or actually recorded run. Imported notes also appear on Olivia's messages list when available.

Post-run recaps are generated AFTER the actual run export is available, then delivered using this ZIP and the real runID. They cannot be honest pre-run measured recaps. Completion initially shows the Climb image and actual local statistics; if no recap has arrived it does not invent a voice recap. Opening an available linked recap later displays its text/audio and any matching recorded local stats.

The included stride-example-coach-message.zip is a SILENT DEMO, not an athlete performance report or a generated Olivia recording.
