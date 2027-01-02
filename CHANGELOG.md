# Changelog

## [Unreleased]

- The app for the Mac has the entitlements it asks for and no other.

## [0.7.0] – 2027-01-02

On spezado 0.7.0. Update spezado on every device of synchronised books.

- **Where entries in your books are dated more than a day ahead** – the clock of a device was wrong – every page says so: which
  device, how many, up to when, and what to do. They count in every sum; until their time has come, no period can be closed.
- The spezado the app installed is replaced by 0.7.0: the app asks first, and the books stay as they are. On a Mac, macOS may ask
  for the keychain again.
- The client follows the API of spezado 0.7.0. A spezado from elsewhere still has to be 0.4 or newer; before 0.7.0 it does not
  tell what is dated ahead.

## [0.6.1] – 2027-01-02

On spezado 0.6.1. The trade tax multiplier of your municipality in the app, and clear words where macOS asks for the keychain.

- The page *Reports* shows the trade tax multiplier by the time it applies, and changes it from a date on – not below the least
  of that year, 280 % from 2027.
- Where a multiplier set before is too low from 2027, the page says so at its top: from when, and what to do.
- **Where spezado does not get the key of your books from the keychain of macOS, the app says so** and what to do: while macOS
  most likely still asks, and at once where it was refused – after an update as at any other start. It waited for a minute and
  said “Connection refused”. Trying again goes on with the spezado that waits; macOS does not ask twice.
- The page to update says beforehand that macOS may ask for the keychain, and what to choose.
- Where spezado ends while starting for another reason, the app says what spezado said. Not on Windows yet.
- The client follows the API of spezado 0.6.1. A spezado from elsewhere still has to be 0.4 or newer; before 0.6.1 it tells only
  the multiplier of today.

## [0.6.0] – 2027-01-02

On spezado 0.6.0, which has the rules of 2027. **Update if you keep German books for 2027.**

- The spezado 0.5 the app installed is replaced by 0.6.0: the app asks first, and the books stay as they are.
- New: a report this version of spezado has no rules of the year for – the Anlage EÜR and income tax of 2027, whose form and
  tariff are not published – stands in the list with its deadline and says so. It was left out before.
- **A trade tax multiplier below 280 %** is refused for 2027, and with it trade tax and corporation tax. The app has no field for
  it: how to state the new one on the command line says the
  [changelog of spezado 0.6.0](https://github.com/spezado/spezado/blob/main/CHANGELOG.md).
- **An update that breaks off says so** and can be tried again. Where the connection was lost in the middle of the download,
  the page waited for good; where the app was closed between the download and the start of the new version, the earlier one
  ran on, and the app did not ask again.
- **On a Mac, macOS may ask for the keychain after every update:** once for the app, whose access to spezado is kept there, and
  once for spezado, for the key of your books. The programs are not signed with an Apple developer certificate, so macOS takes
  each new version for another program. If you have just updated, enter the password of your Mac and choose “Always Allow”.
  Your books stay as they are whatever you choose; without its key spezado cannot open them until you allow it.
- Where the app was refused its entry, it stayed blank. It now offers to pair, and asks again when it next starts.
- The client follows the API of spezado 0.6.0. A spezado from elsewhere still has to be 0.4 or newer.

## [0.5.0] – 2026-12-31

On spezado 0.5.0. Nothing changes in what the app does.

- A spezado 0.4 the app installed is replaced by 0.5.0, as before: the app asks first, and the books stay as they are. One from
  elsewhere still has to be 0.4 or newer.
- The design system is that of kernoid 0.13.2 (`kernoid_ui`, `kernoid_l10n`), whose widgets are those of 0.12.
- The client follows the API of spezado 0.5.0, which is that of 0.4.2.

## [0.4.2] – 2026-12-29

On spezado 0.4.2, and from now on with its version numbers: apps 0.4.x belong to spezado 0.4.x. 0.3.0 has a tag, but was never
released. **Update if you use 0.2.0:** the spezado 0.3.0 it installed can be brought down by a small PDF made for it
([GHSA-232f-f577-vx98](https://github.com/spezado/spezado/security/advisories/GHSA-232f-f577-vx98)).

### Added

- **The app updates the spezado it installed:** it asks first, downloads the new version and checks it, ends the old one,
  starts the new one on the same books and pairs again. spezado 0.4 takes the books over when it first starts and encrypts
  them; the old files stay beside them in the folder `before-0.4`, unencrypted, to be deleted by hand.
- A spezado from elsewhere that is older than 0.4 is named as too old, instead of pages that fail.
- **Receipts are read:** a photo or a PDF without an e-invoice comes with a booking proposal from its text, to be checked;
  the account can be changed.
- The other party of an e-invoice becomes a contact, one there is or a new one.
- Documents are found by the words in them, and show until when the law wants them kept.

### Changed

- **On kernoid's design system:** every page uses `kernoid_ui` 0.12 (MIT) in spezado's brand – no Material, no Cupertino. Its
  shell is left out on purpose: it needs kernoid's native library and account, and the apps speak only spezado's API.
- Narrow windows show the pages in a menu at the top.
- The address of a spezado on this device is filled in when pairing.
- Pinned: spezado 0.4.2; the client follows its API. Built with Flutter 3.50.
- A release has one file `SHA256SUMS` instead of a `.sha256` beside each archive.

## [0.2.0] – 2026-10-29

- **spezado installs itself:** on the first start, the desktop app downloads spezado from its release, checks it
  against the SHA-256 pinned in the app, starts it with its icon in the menu bar or the system tray (`spezado tray`;
  on Linux `spezado serve`), pairs with it and – if wanted – has it start at login. Nothing to do in a terminal; a
  spezado that runs already can still be paired with its code. spezado keeps running when the app closes; the app
  starts it again if it does not answer.
- **macOS:** no App Sandbox for the direct download, so that the app, the terminal and the web app share one
  workspace and the app can start spezado.
- `tool/pin_spezado.dart VERSION` pins the spezado release and its checksums; pinned: spezado 0.3.0.
- The client follows the API of spezado 0.3.0 (generated from its `api/openapi.json`).

## [0.1.0] – 2026-10-29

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
