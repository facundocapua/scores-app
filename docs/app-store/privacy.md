# App Privacy answers

## Result for App Store Connect

**Data Not Collected.** Answer "No, we do not collect data from this app" in the App Privacy section.
Tracking: No. Privacy policy URL: https://facundocapua.github.io/scores-app/privacidad/

## Verification against the code

| Check | How | Result |
|---|---|---|
| Network use | grep for `URLSession`, `Network`, `WebKit`, `SafariServices`, `http(s):` in `Porotos/**/*.swift` | No networking code, no URLs. |
| SDKs, analytics, ads | `project.yml` has no dependencies or packages; imports are Apple frameworks only (SwiftUI, SwiftData, AVFoundation, Vision) | None. |
| Identifiers, location, contacts, tracking | grep for CoreLocation, AdSupport, AppTrackingTransparency, Contacts | None. |
| Storage | SwiftData store, local only (`cloudKitDatabase: .none` in `Persistence/Store.swift`). `UserDefaults` only for the test mode switch. | Stays on the device. |
| Camera | `Games/Burako/TileCounter/Camera/CameraController.swift` reads video frames; `Vision/` (Apple Vision text recognition) and the segmenter run on device. Frames are analyzed in memory. | Not saved, not sent. |
| Camera test mode ("Modo prueba del contador") | `TestMode/TestModeStore.swift` writes full-resolution JPEG and JSON only when the owner turns the switch on (off by default), into Application Support/CounterTestMode inside the app, never the camera roll. Files leave the device only if the owner shares them by hand. | See note below. |

### Nothing contradicts "Data Not Collected", with one caveat

Apple defines "collect" as data transmitted off the device. The test mode keeps files on the device and only the owner can export them, so it is not collection. If the test mode ever uploads anything, this answer must be revisited. The test mode is still in the app today; consider hiding or removing it before the public release (owner decision; left untouched). The privacy policy page already describes it.

### Permissions

Only `NSCameraUsageDescription` (Spanish text saying the image is not saved and does not leave the phone). No photo library, microphone or location strings.

## Privacy manifest

Apple requires `PrivacyInfo.xcprivacy` for apps using required-reason APIs.

- It was missing. Added `Porotos/PrivacyInfo.xcprivacy`. XcodeGen picks it up from the target's `Porotos` source folder, so no `project.yml` change was needed; confirmed it lands in the built `.app`.
- `NSPrivacyTracking` false, no tracking domains, no collected data types.
- `NSPrivacyAccessedAPICategoryUserDefaults` with reason `CA92.1` (the app reads and writes its own settings: `UserDefaults.standard.bool(forKey:)` and `@AppStorage` for the test mode switch).
- Not declared: file timestamp APIs (the code lists files by name only; no `creationDate`, `modificationDate` or `stat`), system boot time, disk space, active keyboards. Grep found none. `Date()` is not on Apple's list.
- If another PR adds a widget extension (Live Activity), check whether that target needs its own manifest (for example App Group `UserDefaults`, reason `1C8F.1`).
