# Releasing Porotos

Two GitHub Actions workflows live in `.github/workflows/`:

- `ci.yml` runs on every pull request and every push to `main`. It installs XcodeGen, generates the project and runs `xcodebuild test` on an iPhone simulator. No secrets needed.
- `release.yml` archives a Release build and uploads it to App Store Connect (TestFlight). It needs the secrets below.

Team `479DNA9G49`, bundle id `com.facundocapua.porotos`.

## 1. Create the App Store Connect API key

1. Open App Store Connect, then Users and Access, then Integrations, then App Store Connect API (Team Keys).
2. Click `+`, name it (for example `GitHub Actions`) and give it the **App Manager** role. This role is enough to upload builds and let Xcode manage signing.
3. Note the **Key ID** and the **Issuer ID** (shown at the top of the page).
4. Download the `AuthKey_<KEYID>.p8` file. Apple lets you download it only once. Keep it out of the repository.

## 2. Add the repository secrets

In GitHub: Settings, Secrets and variables, Actions, New repository secret.

| Secret | Value |
| --- | --- |
| `ASC_KEY_ID` | The Key ID, for example `ABC123DEFG` |
| `ASC_ISSUER_ID` | The Issuer ID (a UUID) |
| `ASC_KEY_P8` | The contents of the `.p8` file, either raw (including the `BEGIN`/`END PRIVATE KEY` lines) or base64: `base64 -i AuthKey_<KEYID>.p8 \| pbcopy` |

The workflow writes the key to a temporary file on the runner and deletes it at the end.

## 3. Trigger a release

- Push a tag that matches `v*-build.*`:

  ```sh
  git tag v0.1.0-build.1
  git push origin v0.1.0-build.1
  ```

- Or run it by hand: Actions, Release, Run workflow.

The marketing version comes from `MARKETING_VERSION` in `project.yml`; the tag name is only a label, so bump `project.yml` before tagging a new version.

### Build number

`CURRENT_PROJECT_VERSION` is set on the command line to the UTC timestamp `YYYYMMDDHHMM` (for example `202612051430`). Reasons:

- It is always numerically larger than the manual builds (`YYYYMMDDn`, last one `202612031`), because it has 12 digits instead of 9.
- It increases with time, so it never collides with a previous upload, even for several releases in one day.
- It needs no counter or state. Run numbers would reset or wrap, and tags are not guaranteed to be sequential.

If you ever go back to manual uploads, use a number larger than the last automated one (or keep using the timestamp).

After the upload, App Store Connect processes the build for a few minutes before it shows up in TestFlight.

## Manual fallback

Run these on a Mac signed in to the Apple Developer account in Xcode (or add the `-authentication*` flags used in the workflow). Use any number larger than the last uploaded build.

```sh
xcodegen generate

BUILD=$(date -u +%Y%m%d%H%M)

xcodebuild archive \
  -project Porotos.xcodeproj -scheme Porotos -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath build/Porotos.xcarchive \
  -allowProvisioningUpdates \
  DEVELOPMENT_TEAM=479DNA9G49 CURRENT_PROJECT_VERSION="$BUILD"

cat > build/ExportOptions.plist <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>479DNA9G49</string>
  <key>signingStyle</key><string>automatic</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
  <key>uploadSymbols</key><true/>
</dict>
</plist>
PLIST

xcodebuild -exportArchive \
  -archivePath build/Porotos.xcarchive \
  -exportOptionsPlist build/ExportOptions.plist \
  -exportPath build/export \
  -allowProvisioningUpdates
```

`build/` is gitignored. To authenticate with the API key instead of the Xcode account, add `-authenticationKeyPath /path/AuthKey_<KEYID>.p8 -authenticationKeyID <KEYID> -authenticationKeyIssuerID <ISSUER>` to both commands.

## Notes

- Both workflows run on the `xcode-27` runner label (the image's default Xcode is 27). The `macos-26` image only has Xcode 26.x, whose compiler crashes on this project. If GitHub renames the label, adjust it in both files.
- Releases run one at a time (`concurrency: release`).
