# e_viewer_core

Flutter package for an offline EPUB library. The public entry point is
`LibraryRoot` from `package:e_viewer_core/e_viewer_core.dart`. Mount it once
under a Material app with Material icons enabled. The host provides the
platform configuration for file selection, storage and loopback WebView access.
The package does not contain an Android or iOS application.

## Verify from this directory

```sh
flutter pub get
dart run build_runner build
flutter analyze
flutter test
node --test test/library_js/*.mjs
```

The generated Drift file is checked in. Regenerate after changing the schema.
For the optional headless browser tests, see [reader checks](test/library_js/README.md).
These exercise HTML and JavaScript using synthetic EPUBs, not a mobile WebView.

## Notices

- [MIT license](LICENSE) for the original library code.
- [foliate-js source and pin](assets/foliate/VENDORED.md) · [MIT](assets/foliate/LICENSE).
- Bundled zip.js: [BSD-3-Clause](assets/foliate/vendor/LICENSE.zip.js).
  [Upstream notice](https://github.com/gildas-lormeau/zip.js/blob/v2.8.22/LICENSE)
  from the version in the pinned foliate-js dependency lock.
- [fflate source and checksum](assets/library_reader/vendor/VENDORED.md) · [MIT](assets/library_reader/vendor/LICENSE.fflate).
