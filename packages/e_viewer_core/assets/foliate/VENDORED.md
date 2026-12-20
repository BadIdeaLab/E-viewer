# foliate-js (vendored)

- Source: https://github.com/johnfactotum/foliate-js
- Commit: 78914aef4466eb960965702401634c2cb348e9b1 (2026-05-01)
- License: MIT (see `LICENSE`); `vendor/zip.js` is BSD-3-Clause.

Only the modules the EPUB path needs are copied, unmodified. The upstream API
is explicitly unstable, so this is pinned on purpose: update by replacing the
files from a newer commit and re-running the reader checks, never piecemeal.
