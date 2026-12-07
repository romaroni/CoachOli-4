# TestFlight distribution for Stride

TestFlight distributes private beta builds through Apple's TestFlight app. It does not require a public App Store release or Developer Mode on testers' devices. Builds expire after 90 days.

## One-time Apple account setup

The current Xcode screenshots show a free Personal Team. TestFlight requires an active paid Apple Developer Program membership (normally US$99/year; local pricing and eligibility vary). Enroll with the Apple Account that will own Stride at https://developer.apple.com/programs/enroll/ . Complete any account agreements Apple requests.

Once membership is active, choose the paid team for BOTH Stride and StrideWatch in Signing & Capabilities. Retain the existing bundle identifiers if Apple allows them on that team. If registration reports an identifier conflict, resolve the registration before changing identifiers. A different identifier creates a separate app and does not inherit this app's local data.

In https://appstoreconnect.apple.com/ create an iOS app record for Stride using the phone bundle identifier. Select primary language and an internal SKU such as stride-personal-ios. Use an available app name if Stride is taken. Set the App Store Connect category to Health & Fitness; the category in the Xcode project does not set this listing field.

Before changing distribution/team, export history and plan, and retain original session/audio ZIPs. These exports are partial backups, not a full restore of GPS routes and audio. Do not delete the existing iPhone installation. Verify history, routes and library after the first TestFlight update; preserve the old installation if a separate app identity is required.

## First upload from the Mac

1. Open the latest Stride.xcodeproj. Confirm both targets use the paid team and matching release versions/builds.
2. Choose the Stride scheme and Any iOS Device (arm64), or the equivalent generic iOS device destination.
3. Product > Archive. Archive the PHONE app: it embeds the Watch companion.
4. In Organizer, choose Validate App, resolve any errors, then Distribute App > App Store Connect > Upload (wording may vary by Xcode version).
5. In App Store Connect > Stride > TestFlight, wait for processing. Answer export-compliance questions according to the app's actual encryption use. Fill beta description, feedback email and any required contact/test information.
6. Create an internal testing group, add your own eligible App Store Connect account as a tester, and add the processed build. Internal testing generally does not need external Beta App Review. External testing requires Apple's beta review, usually for the first build and whenever Apple requests it.
7. Install TestFlight from the App Store on the paired iPhone. Accept the invitation and install Stride. Check Watch installation through TestFlight's Watch option if offered, or the iPhone Watch app > Available Apps. The Watch companion is shipped with the phone build; it is not uploaded as a separate app.

TestFlight avoids development signing/trust and the need to enable Watch Developer Mode for installation. It is not a confirmed fix for the unresolved Watch installation issue: the embedded Watch build must still pass validation, processing and device installation.

## Each subsequent update

The source release generator owns RELEASE_VERSION and RELEASE_BUILD, sets Display Name to Stride, fills the Health & Fitness category, and gives phone/Watch matching metadata. Increment the build for each new upload. Version changes reflect a new release; never reuse a previously uploaded version/build pair.

Our workflow: prepare source and checks here, archive/upload on a Mac with Xcode and authorized signing, then install updates in TestFlight. This Linux workspace cannot produce a signed Apple archive or upload one without a Mac/signing setup. Automatic uploads can be configured later with Xcode Cloud or macOS CI connected to a source repository and the paid Apple team.


0.8.0 adds a third target, StrideLiveActivity. Sign it with the same paid team as Stride and StrideWatch before archiving the phone scheme. The phone archive embeds both companions; no separate extension upload. Native archive validation is still required.
