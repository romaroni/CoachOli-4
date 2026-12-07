# Request for Olivia (Muse)

Olivia, please give me a current coaching and app review covering these areas:

1. **Goals and objectives:** confirm my primary running goal, distance, target
   date, training availability and specific objectives/success criteria. Separate
   confirmed goals from your suggestions. Ask me for anything you do not know.
2. **Previous sessions:** review my actual saved run history and compare it with
   the intended sessions. Report completion/skips, time, distance, average pace
   where meaningful, perceived effort and my notes. Identify each assessment by
   the real run ID supplied in the export. Explain trends supported by the data
   and any limits. Do not invent runs, heart rate, GPS routes or outcomes.
3. **App feedback:** report issues or friction you have evidence for, along with
   suggested improvements. Give each item a priority. For observed bugs, include
   reproduction steps and expected versus actual behavior. Clearly label ideas
   you have not tested as suggestions.

I will attach `request-for-olivia.json` exported from Stride → Muse → Prepare
request for Olivia. It contains my current goal, plan, saved session summaries
and these questions. The file includes effort and personal notes, but excludes
raw GPS route points. If I am still using an older app build, I can instead
attach stride-history.json and stride-plan.json from its existing exports.
If I have not attached any of these yet, ask me for them rather than
claiming to know my phone's run history.

Return **olivia-review.json** using `Examples/coach-review.schema.json` in the
updated Muse kit. Include `goal: null` when a goal is not confirmed, list the
objectives, provide a performance summary, add assessments keyed by actual
`runID`, and give prioritized app feedback. Do not use example IDs as my real
runs. I will preview and import the report into Stride; its goals can be applied
there and its app feedback can be shared back with the app developer.

Continue to generate my actual training sessions as separate Stride session ZIPs
including your generated Olivia audio. The review JSON does not replace those
session packages.
