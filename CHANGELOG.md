# Changelog

## Unreleased

- **On kernoid's design system:** every page uses `kernoid_ui` (MIT, from kernoid's release 0.10.0) in spezado's brand
  – no Material, no Cupertino. Its shell is left out on purpose: it needs kernoid's native library and account, and
  the apps speak only spezado's API.
- Narrow windows show the pages in a menu at the top.
- The address of a spezado on this device is filled in when pairing.
- Built with Flutter 3.50.

## 0.2.0 – 2026-10-29

- **spezado installs itself:** on the first start, the desktop app downloads spezado from its release, checks it
  against the SHA-256 pinned in the app, starts it with its icon in the menu bar or the system tray (`spezado tray`;
  on Linux `spezado serve`), pairs with it and – if wanted – has it start at login. Nothing to do in a terminal; a
  spezado that runs already can still be paired with its code. spezado keeps running when the app closes; the app
  starts it again if it does not answer.
- **macOS:** no App Sandbox for the direct download, so that the app, the terminal and the web app share one
  workspace and the app can start spezado.
- `tool/pin_spezado.dart VERSION` pins the spezado release and its checksums; pinned: spezado 0.3.0.
- The client follows the API of spezado 0.3.0 (generated from its `api/openapi.json`).

## 0.1.0 – 2026-10-29

The first preview, for the desktop, against spezado 0.1.0 on the same device.

- Pairing with the code `spezado serve` shows, or its whole link; a token of the device's own, kept in the keychain
  (on macOS the login keychain) until spezado revokes it.
- Setting up books: profit by cash basis or double entry, VAT, the state whose holidays move deadlines, SKR 03/04.
- Overview, journal with reversals, booking a gross amount or lines, accounts with ledgers and opening balances,
  bank statements (camt.053, MT940, CSV) and open entries, documents and e-invoices, invoices as XRechnung or
  ZUGFeRD, reports with CSV, review, closing and the GoBD export – as in spezado's web app.
- German and English; light, dark or like the system; spezado's brand with Domitian for headings.
- Live: pages read again whenever the books change (Server-Sent Events).
- The client of the API generated from `api/openapi.json` by `tool/generate.dart`.
- Archives for macOS (universal), Windows (x86_64) and Linux (x86_64, arm64) with SHA-256 checksums; not signed by a
  publisher yet.
