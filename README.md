# E-viewer

A standalone offline EPUB library and reader.

Android 10+ (API 29) and iOS 16+. Both use `io.github.badidealab.eviewer`.
The root Flutter app mounts [e_viewer_core](packages/e_viewer_core/README.md)
directly. Books and reading progress belong to this app's private storage.

## Development

Use Flutter 3.41 or later with Dart 3.11 or later. From the repository root:

```sh
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run -d <device-id>
```

Run the core suite separately from `packages/e_viewer_core`. For iOS use
macOS, Xcode and CocoaPods. The Podfile enables document picking only.
No release credentials are included.

## Smoke test

Launch into the shelf, import a disposable EPUB using the system file picker,
open it, turn a few pages and return. Relaunch and open the same book to verify
that reading resumes. Test without external network access: the WebView reads
the bundled engine and selected book through a loopback server on 127.0.0.1.

## Unsigned iOS build

The [manual workflow](.github/workflows/ios-unsigned.yml) requires
`BadIdeaLab` as repository owner, original actor and rerun actor. It has
read-only repository access and does not run on pushes or pull requests.
Once the workflow is on the default branch, select **Actions → Build unsigned
iOS IPA → Run workflow** and choose a trusted revision.

Download the artifact within seven days and extract the outer ZIP. In
PowerShell, compare `Get-FileHash .\E-viewer-ios-unsigned.ipa -Algorithm SHA256`
with the included checksum and build log. Sign the IPA locally before
installing on an iPhone. No Apple credentials or signing files belong in
this repository or workflow.
