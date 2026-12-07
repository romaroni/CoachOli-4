# Signing setup — Rodrigo Maroni (Personal Team)

On the Mac, open Terminal in this extracted Stride folder and run:

```sh
python3 Scripts/setup_signing.py
```

The script reads the existing signed Stride iPhone build in DerivedData, checks its bundle id and TeamName (Rodrigo Maroni), and copies its 10-character TeamIdentifier to DEVELOPMENT_TEAM in Config.xcconfig. All three targets inherit that project configuration. It creates Config.before-signing.xcconfig once. It does not log in, change an Apple account, read private keys or enroll in a paid program. It refuses ambiguous/missing teams. Build Stride once manually on the Mac if no prior signed build exists, or pass --team-id with the actual Team ID. The Apple Development certificate's identifier is not assumed to be the Team ID.

Reopen Xcode after the script if necessary. Targets must not have conflicting per-target DEVELOPMENT_TEAM overrides; a clean copy of this generated project has none. Your Apple Account must already be signed in to Xcode. Preserve Config.xcconfig between updates, or rerun the script to detect the Team from the signed build again.

The iPhone target now has Clinical Health Records (`com.apple.developer.healthkit.access = [health-records]`) and HealthKit Background Delivery enabled. The Watch target has Background Delivery enabled; clinical records are not a Watch feature. The Live Activity target has neither Health entitlement.

These are signing entitlements, not implemented data-reading features. Stride does not request clinical-record authorization or read clinical records. Background Delivery does not itself add observer queries or new background data ingestion. The existing workout/heart-rate behavior is unchanged.

Apple's provisioning service controls which capabilities your Personal Team may use. If Xcode rejects an entitlement, setting a Team ID cannot override that restriction. Clinical Health Records is unnecessary for running/heart rate; if rejected, remove that requested option from the iPhone target rather than changing the app identifier or deleting your app data. Device registration, trust and provisioning still occur through Xcode on your Mac.

Native automatic detection/signing cannot be executed in the Linux workspace. The explicit-ID script path was tested in an isolated fixture for idempotency, backup and invalid-input handling. Project/entitlement checks passed; actual provisioning and device installation remain pending.
