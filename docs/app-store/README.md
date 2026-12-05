# App Store submission

Nothing here is submitted automatically. Everything is prepared to paste into App Store Connect.

- `listing.md`: name, subtitle, promotional text, description, keywords, URLs, category, age rating.
- `privacy.md`: App Privacy answers ("Data Not Collected") and the privacy manifest notes.
- `screenshots/6.9-inch/` (1320x2868) and `screenshots/6.5-inch/` (1242x2688): 6 each, in upload order: Home with matches in progress, Truco, Generala (4 players), Burako calculator, result, players.

## Checklist

1. **Version.** `MARKETING_VERSION` is `0.1.0` in `project.yml`. Bump to `1.0.0` for the first release.
2. **Build number.** Builds use `YYYYMMDDn` (for example 202612041) and must be higher than the last one uploaded to TestFlight.
3. **Export compliance.** `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption: NO` is set in `project.yml`, so App Store Connect skips the encryption question. The app has no networking and no encryption beyond the OS.
4. **Privacy.** `PrivacyInfo.xcprivacy` is in the target. App Privacy: Data Not Collected. Privacy policy URL set.
5. **URLs.** Check the support and privacy pages load (GitHub Pages deploys on push to main).
6. **Screenshots.** Upload the 6.9-inch set (required) and the 6.5-inch set. iPhone only, no iPad.
7. **Metadata.** Paste from `listing.md`. Primary language: Spanish (Argentina). Price: free. Age rating 4+.
8. **App Review information.** No sign-in required. Notes to paste:

   > Porotos is a scorekeeper for Truco, Generala and Burako. It has no accounts, no network access and no in-app purchases, so no sign-in is needed. The camera is optional and only used in Burako: open a Burako match, tap "Anotar mano", then the camera icon next to "Fichas en mesa" or "Fichas en mano" to count tile points on the device. Images are analyzed on the device and are never saved or sent. Without Burako tiles, the same fields can be typed by hand. The app is in Spanish.

   Contact: me@facundocapua.dev.
9. **Release.** Choose manual or automatic release.

## Regenerating the screenshots

DEBUG builds accept `-seedDemoData` (in-memory store with demo players and matches, see `Porotos/App/DemoData.swift`) and `-demoScreen home|truco|generala|burako|result|history|players|new-truco|new-generala|new-burako`. Compiled out of Release.

```
xcrun simctl status_bar <udid> override --time 9:41 --batteryState charged --batteryLevel 100
xcrun simctl launch <udid> com.facundocapua.porotos -seedDemoData -demoScreen truco
xcrun simctl io <udid> screenshot out.png
```

Captured on iPhone 16 Pro Max (6.9") and iPhone 11 Pro Max (6.5") simulators. Not captured: the camera tile counter (needs a real camera) and Dynamic Type or light/dark variants.
