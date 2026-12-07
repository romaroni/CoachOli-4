# Watch installation: unresolved device-side verification

The reported evidence shows the real iPhone, but no real Watch, in both xcdevice and devicectl. The Series 12 entry is a simulator, not the Ultra. The current source defines a watchOS application embedded under Stride.app/Watch, matching versions, a Watch bundle id derived from the phone, and the matching WKCompanionAppBundleIdentifier. Source checks do not verify the signature or provisioning profile of the built app.

This release stops sending WatchConnectivity updates when the Watch companion is absent. That avoids WatchAppNotInstalled errors; it does not fix watchOS integrity verification or make an undiscovered Watch visible.

On the Mac, after building the Stride scheme for a physical iPhone, run from the project folder:

```sh
python3 Scripts/check_watch_install.py
```

The script reads the newest physical-iPhone Debug build in Stride DerivedData, checks the actual embedded Watch bundle, matching identifiers and versions, verifies local signatures, reports profile expiry/device count and lists discovered devices. It makes no configuration changes. For a particular build:

```sh
python3 Scripts/check_watch_install.py "/absolute/path/to/Stride.app"
```

If you obtain the physical Watch UDID, supply it as a second argument to check whether that specific Watch is in the development profile. A matching team alone does not establish device coverage. Do not share private certificates/keys or full provisioning profile files; this diagnostic prints only selected metadata.

Use the same signing team for Stride, StrideWatch and the new StrideLiveActivity extension. Set DEVELOPMENT_TEAM once in Config.xcconfig if appropriate, or select the team for each target. The extension must be signed too. Do not change the existing phone bundle identifier to bypass a Watch error: that creates a separate app/data container.

If local packaging/signature checks fail, use the named failed check to correct the build. If they pass and the Watch remains absent from discovery, this remains a developer-device connection/support/trust issue. The project cannot enable Watch Developer Mode, register the physical Watch, or repair that pairing from this Linux workspace. TestFlight avoids development provisioning on testers' devices but requires a paid developer team and a valid archived/uploaded build; it is not a verified resolution yet. Do not erase or unpair the Watch as a default troubleshooting step.
