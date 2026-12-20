# EPUB WebView compatibility checks

Run the JavaScript API and streaming ZIP tests with Node 22+ (no npm install required):

```sh
node --test test/library_js/*.mjs
```

To run the actual Flutter loopback server and reader page inside headless
Chromium, install Edge/Chrome and run:

```sh
flutter test --dart-define=RUN_READER_BROWSER_TESTS=true test/library/reader_browser_test.dart
```

Windows Edge and common Chrome/Chromium locations are detected automatically.
Set `READER_BROWSER` to an explicit executable path on other hosts.
The browser checks are opt-in, so normal Flutter tests do not require Node or
Chromium. Each run creates and removes its own temporary browser profile.

The checks cover native raw DEFLATE, a constructor that exists but rejects
`deflate-raw`, a missing constructor, and a combined legacy environment without
`Object.groupBy`, `Map.groupBy` or `Array.prototype.findLastIndex`.
Browser checks use a compressed EPUB with two chapters and an illustration,
and verify page turning, TOC navigation, last-chapter navigation, CFI restoration,
the production CSP and the absence of remote/WASM requests.
Real pointer tests cover taps, swipes, selection and LTR/RTL chapter boundaries.
Single-image chapter tests cover portrait/landscape, changed margins, exactly
one content page, forward/backward chapter transitions, and scrolled-mode opt-out.
Text, captions, multiple images and inline SVG are excluded from normalization.
Continuous reading checks use native wheel and touch input across chapter
boundaries in both directions, reflow below the current line, a settings change,
CFI restoration on reload, progress jumps, and switching back to pagination.
Four short trailing sections exercise the three-document limit in both
directions. The tests inspect actual visible paragraphs, not just scrollTop.

Two additional checks target a specific local regression fixture (31 spine
items with known section layouts). Leave `READER_TEST_EPUB` unset for the
portable suite. Only set it to an authorized copy of that fixture.
This case also checks a delayed navigation, failed preload and retry, a change
in height above the current position, internal links, image zoom and the number
of live blob URLs after revisiting the same chapters.
The legacy profile removes the identified APIs in a current Chromium browser;
it does not replace final testing on the actual WebView 101 device.
