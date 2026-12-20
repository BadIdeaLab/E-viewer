# fflate

- Version: 0.8.2 (MIT, see LICENSE.fflate).
- Upstream: https://github.com/101arrowz/fflate/tree/v0.8.2
- Distribution: https://cdn.jsdelivr.net/npm/fflate@0.8.2/esm/browser.js
- `fflate.js` is the unmodified browser ES module from that pinned release.
- SHA-256: `8cc1f687e0159e977addb6b85e274dbd11e622cf151f4fcb7b85d49622ea43e7`.

Only its synchronous streaming `Inflate` API is used, through the reader's
TransformStream adapter. It needs no worker, WASM, network request or eval.
The module is loaded only when native raw DEFLATE is unsupported.
