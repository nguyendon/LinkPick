# LinkPick

Choose which Google Chrome profile opens a link from Mail, Slack, Messages, or another Mac app. LinkPick lives in the menu bar and can remember your choice for each hostname.

## Download

[Download the latest DMG and checksum](https://github.com/nguyendon/LinkPick/releases/latest)

Requires macOS 14 or later on Apple silicon or Intel and Google Chrome in Applications. Open the DMG, drag LinkPick into Applications, then launch it from there.

The app inside the DMG is signed with Developer ID and notarized by Apple. The notarization ticket is stapled to the app.

## Install from source

You need macOS 14 or later, Google Chrome in `/Applications`, and Xcode 16 or later with Swift 6 and the command-line tools configured.

```sh
git clone https://github.com/nguyendon/LinkPick.git
cd LinkPick
./build.sh --install
open ~/Applications/LinkPick.app
```

This builds an ad hoc signed app for your Mac. Quit any running copy before updating. To build without installing, run `./build.sh` and look in `dist/LinkPick.zip`.

## Pick a profile

1. Choose **Open Link** in the menu bar to try the picker with a web address.
2. Choose **Set as Default Browser** and approve the macOS prompt to handle external links. You can switch back to Chrome in **System Settings → Desktop & Dock → Default web browser**.
3. Open a link from another app. Search for a profile, then click it or press Return for the first match. Escape cancels.
4. Check **Remember for this domain** before selecting a profile to skip the picker next time. For example, a choice for `github.com` applies to all paths and ports on that hostname, but leaves `gist.github.com` independent.

Hold Option while opening a link to override a saved choice. Check the box again to replace it, or use **Saved Domains → Forget** to remove it.

Links inside a browser and apps that bypass the default browser generally bypass LinkPick.

## Profile access and privacy

LinkPick reads Chrome’s local profile list and pictures. If macOS blocks access, choose **Connect Chrome Folder** and select `~/Library/Application Support/Google/Chrome`. LinkPick stores a folder bookmark for future launches.

Alternatively, run `./sync-profiles.sh` from the checkout to import names and directory IDs. This fallback has no photos. Refresh it after changing or deleting profiles because Chrome can reuse directory IDs.

- The profile index lives in `~/Library/Application Support/LinkPick/profiles.json`. Profile names can include email addresses.
- Saved rules contain a hostname and a profile directory ID in local app preferences.
- LinkPick passes the full URL to Chrome as a launch argument. It has no analytics or remote service.

## Development

Run `./build.sh --dmg` to package both architectures and generate a SHA-256 checksum in `dist/`.

Run `./test.sh` for lint, type checks, and tests with temporary sample profiles. Add `--chrome` to launch headless Chrome with an isolated data directory. Keep personal profile files and screenshots with identifying details out of contributions.

[MIT license](LICENSE)

## Releases

Open [Actions → Release](https://github.com/nguyendon/LinkPick/actions/workflows/release.yml) and run the workflow on `main`.

- **build** tests the universal app, creates an archive, mounts the DMG and checks its contents. No Apple key is required.
- **verify** also signs the app with cloud-managed Developer ID, submits it to Apple and checks the stapled ticket and Gatekeeper assessment inside the DMG. Nothing is published.
- **publish** runs the same checks and creates a GitHub release with the DMG and SHA-256 checksum. First bump both version fields in `Info.plist` on main. Existing version tags are rejected.

### Maintainer setup

Restrict the GitHub environment `release` to the `main` branch. Set its variable `APPLE_TEAM_ID` and add three environment secrets from a dedicated [App Store Connect team API key](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api). The key must have permission for cloud-managed Developer ID signing and notarization. Team keys can affect all apps on the Apple team. Limit repository write access and review changes to release code before running it.

- `ASC_KEY_ID` — key ID
- `ASC_ISSUER_ID` — issuer UUID
- `ASC_PRIVATE_KEY` — original multiline contents of the downloaded .p8 file

Keep credentials outside the checkout. Use the environment secrets UI or pipe the file into `gh secret set ASC_PRIVATE_KEY --env release`. Run **verify** before the first **publish**.
