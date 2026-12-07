# Coach Oli 0.13.1 (23): Xcode-reported build fix

The user’s Xcode build of build 22 reported WorkoutService: missing completion argument for add(_:completion:), plus a WatchHeartRateMonitor nested-closure capture warning.

WorkoutService now calls the HealthKit completion-handler overload explicitly and wraps it with a checked throwing continuation. Success resumes normally; an error or false result throws into the existing local-HR-preserving failure path. The Health insertion count is set only after confirmed success.

The Watch startup Task now explicitly captures self, and the watchdog’s nested MainActor Task explicitly captures self weakly. This removes the implicit strong/weak capture mismatch while leaving the repeating timer weak.

No heart-rate transport/data contracts or interval timing behavior changed. Phone/Watch/Live Activity versions are synchronized at 0.13.1 (23). Team VX97R2LJGS and bundle IDs retained. Install over the existing app; do not delete app data.

Python project/artifact/contract checks pass. Native compilation remains unverified in Linux; the user’s screenshot is the observed native failure, not evidence of a subsequent successful build. Run 14 Health/device acceptance is still pending as described in HEART_RATE_STREAM.md.
