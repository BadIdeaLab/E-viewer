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

## Publish an unsigned pre-release

Only BadIdeaLab may run **Actions → Publish unsigned pre-release** on
`main`. Enter `v0.1.0-alpha.3` for `version: 0.1.0+3`; the alpha number
must match the build number. A push never publishes a release.

One-time setup as BadIdeaLab:

1. In Settings → Environments create `prerelease`. Under deployment branches
   and tags allow **only the branch main**. No reviewer is needed for
   unattended publishing.
2. Create an expiring fine-grained personal access token owned by BadIdeaLab
   for **only BadIdeaLab/E-viewer**, with Contents: Read and write and
   the required read-only Metadata. Store it as an **environment secret**
   named `EVIEWER` in `prerelease`. Never put it in source,
   workflow inputs, build logs or chat. Rotate before expiry.
3. Review the trusted main revision before dispatching. Build jobs receive
   no release token. Both unsigned builds and their checksums must pass
   verification before the draft becomes public. No signing keys are needed.

Both workflows default to Intel (`macos-15-intel`). If capacity is unavailable,
start a **new** run and choose `apple-silicon` (`macos-15`) as the Mac build
host. Re-running an old job retains its original inputs and revision.
Both hosts build for arm64 iPhones.
If main moved, review and dispatch the new revision. An existing tag or
draft blocks publication: inspect it before retrying. No automated cleanup
or overwrite is performed. Confirm the published tag and all four assets
on the Releases page.

## Optional reading diagnostics

Both workflows leave `reader_diagnostics` off by default. Enable it only for
a diagnostic build (locally, `--dart-define=EVIEWER_READER_DIAGNOSTICS=true`).
It exposes a control on the shelf; it does not start recording.

In continuous scrolling mode, try once without recording. Then select
**Record next reading**, pick a scenario and open the book. Repeat one
gesture within 60 seconds. After lifting your finger, tap the text to show
the menu and use the pulse icon to stop and review. Mark what you saw and
whether you were still touching the screen. Review before copying manually.

The opening events and a bounded window of relative timings, chapter
relationships and position changes stay in memory. No book content, paths,
raw reading locators or device identifiers are included. Nothing is uploaded.
Leaving the reader or backgrounding the app discards the in-app report.
The system clipboard is separate and is not cleared by the app.
