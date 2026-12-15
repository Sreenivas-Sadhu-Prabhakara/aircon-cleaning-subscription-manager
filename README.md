# Aircon Cleaning Subscription Manager

Per-unit aircon cleaning subscriptions for Philippine technicians and small firms: what each
household **paid for**, what was actually **delivered**, and what is still **owed**. Offline,
on-device, no account, and it collects no money.

Part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/) - open-source tools
for micro and small businesses in India and the Philippines.
**Explainer:** <https://sreenivas-sadhu-prabhakara.github.io/aircon-cleaning-subscription-manager/>

## What it does

PH households need their aircon cleaned three or four times a year. Technicians sell it one job at
a time and forget to rebook, so the recurring revenue never arrives. The subscription fixes that -
and creates a different problem, which is the one this app is built around.

**A prepaid subscription is an obligation.** If a household pays for four cleanings and receives
two, the firm owes two. So this app keeps two separate counts, *services paid for* and *services
delivered*, and derives everything else by replaying both:

| Figure | What it means |
|---|---|
| Delivered work (earned) | The value of cleanings actually performed. **The only figure here that is revenue.** |
| Held for cleanings not yet delivered | Money collected for work still owed. **A liability, never income.** |
| Marked paid in total | What a named person stated arrived. Never a wallet confirming it. |
| Delivered with nothing marked paid | Work done that no payment has been recorded against. |
| Refunds still to hand back | Owed under the policy applied at a cancellation, until marked paid. |
| Kept on cancellation, work not delivered | Money kept under your own terms for cleanings nobody will ever deliver. |

Those lines are deliberately never added together, and the dashboard cannot show an undelivered
obligation as revenue.

**Scheduling is per unit, not per household.** One home can have three units on three cycles. Each
unit's due date is its own last cleaning plus its own configured interval, so a unit cleaned early
moves its own cycle forward and nothing else moves. A cycle change applies **from the next
cleaning**: it never silently pulls forward a due date that was already worked out, and it never
changes what a household has paid for.

**"No service history" is not "nothing due".** A unit nobody has cleaned has nothing to count a due
date from, so it has none - and it is shown in its own state, with the prepaid cleanings still owed
on it spelled out beside it. It never reads as "not due".

**Payment requests, not payment collection.** See *This tool cannot collect money* below.

**Referral capture asks permission first.** See *Referrals and the Data Privacy Act* below.

## Who it's for

Aircon cleaning and servicing technicians and small firms in the Philippines - the one- to
five-person outfits cleaning split and window units for households and small offices, who sell or
want to sell recurring cleaning, and who today keep the next visit in their head or in a chat
thread.

## The named rules it implements

| Rule | What this tool does about it |
|---|---|
| **Data Privacy Act of 2012 (Republic Act No. 10173)** | Customer names, addresses, mobile numbers and referred contacts stay on the device. No network call of any kind. Referred contacts are kept in a separate list, recorded only after the referrer confirms the person agreed to be contacted, and the app has no way to message them. |
| **GCash and Maya - e-wallets run by e-money issuers supervised by the Bangko Sentral ng Pilipinas** | The app writes a payment request naming the wallet number *you* typed into Settings. It never connects to a wallet, moves money or confirms a payment. It states **no** wallet limit, fee or requirement: those belong to the wallet, change without notice, and must be checked with the provider. |
| **No statutory rate, threshold, slab or deadline** | No regulation sets an aircon cleaning interval, a prepaid service price or a refund percentage. Every number in Settings is your own commercial policy and is editable. The app quotes no circular and invents no section number, because there is none to quote. |

## This tool cannot collect money

It has no connection to GCash, to Maya, to a bank or to any payment gateway. What it does:

1. writes the request - household, unit, cleanings, amount, your own wallet number, a reference to
   quote - as plain text;
2. gives you a `wa.me` or `sms:` link **you** tap on your own device, which opens your own app with
   the message already written, for you to press send;
3. records a payment only when a named person marks it paid, with the day they say the money was
   handed over and the reference they were given.

Everything paid is therefore labelled **"marked paid by <name>"**, never *payment confirmed* and
never *payment verified*. Nothing is recorded as *sent* either, because the app cannot know that
you sent it. The `ACS-` reference is this tool's own, so a transfer can be matched back to one
prepaid block by hand; it is not a bank or wallet reference scheme.

## Referrals and the Data Privacy Act

A referred person's phone number is **somebody else's personal information, supplied by a third
party who had no right to agree on their behalf**. This app treats it that way:

- the form asks the referrer to confirm that the person knows they were referred and is willing to
  be contacted, and **refuses to record the number at all** without it;
- referred contacts are stored in their own list, never mixed into customers;
- the register keeps which customer supplied each number, so you can say where it came from;
- there is no bulk message, no broadcast and no export-and-blast feature anywhere in the app.

**Contacting a referred person is your firm's responsibility under the Data Privacy Act of 2012
(RA 10173), not the referrer's and not this app's.** Call or message them one at a time, say who
referred them, and stop when they ask you to.

## The register

The subscription book decides who is owed work and money, so it is a register, not a table of rows
the app edits:

- **append-only** - no edit screen, no delete button, no back-dating of the recording time;
- a mistake is corrected by appending an entry that **supersedes** the earlier one, naming it and
  the reason; both stay visible and the totals stop counting the superseded one;
- recording time (the device clock) and any date a person asserts (when a clean happened, when
  money changed hands) are separate, differently-named fields;
- every count and balance is **replayed from the entries** each time it is shown. There is no
  stored running total.

**Tamper-evident**, and the word is used because it is implemented: each entry hashes the previous
entry's hash together with its own canonical form, under a version tag (`aircon-event-v1`) so that
adding a field in a later version cannot make today's chains verify as broken. *Check the chain*
re-walks every entry and names the one where it stops matching, and why - a changed amount, a
removed entry and a re-ordered pair each report differently, and each is covered by a test that
mutates a serialised entry.

It is evidence, not protection. Anyone who can rewrite the file can rewrite the chain with it; what
they cannot do is change one entry and leave the rest standing.

## Money

Whole **centavos** in an `int`, never a binary float, with the unit on screen (`PHP 2,400.00`) as
well as in the data model. Two rounding rules, both stated and both tested:

- **a block price split across units** - floor division, with the leftover centavos given one at a
  time to the earliest units, so the parts always add back up to exactly what was charged;
- **a block price split across its cleanings** - every cleaning except the last is worth
  `price / cleanings` floored; the **last** carries the remainder. The deliberate consequence is
  that part-way through a block, earned revenue is never over-stated and the obligation still owed
  is never under-stated.

An amount typed with a third decimal place is **rejected, not rounded** - silently dropping it
would change what a household is asked to pay.

## Install and run

Flutter 3.44 or newer.

```sh
git clone https://github.com/Sreenivas-Sadhu-Prabhakara/aircon-cleaning-subscription-manager.git
cd aircon-cleaning-subscription-manager

flutter pub get
flutter test      # the obligation, scheduling, money and chain rules
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter create --platforms=android,ios .   # only if you want a phone build
flutter run                                # on a connected phone or emulator
```

Platform folders you have not built are **not committed**; `flutter create` above regenerates the
ones you need. No build output is committed either.

### No network, and how that is kept

The app makes **no network call at all**. Four separate things are needed to keep that true on
Flutter, and all four are in place:

1. **The SDK's Roboto is bundled and registered as the family `Roboto`** (`fonts/`, declared in
   `pubspec.yaml`, Apache-2.0 licence beside it). The family *name* matters: the web engine only
   stops asking `fonts.gstatic.com` for Roboto when the family it asks for is the family it finds.
2. **The interface text is plain ASCII**, pinned by `test/ascii_strings_test.dart` with an empty
   allow-list. An em dash, a middle dot or a curly apostrophe each trigger a per-character Noto
   fallback download *even when the bundled font declares the glyph*. That is why this README's
   dashes appear in the app as `-` and why amounts are written `PHP`, not with the peso sign.
   **Re-verify the allow-list after any Flutter SDK upgrade.**
3. **No web build is committed.** A web build loads CanvasKit from a CDN unless it is built with
   `flutter build web --no-web-resources-cdn`, which serves CanvasKit from the app's own files.
   That flag is the only supported way to build this app for the web.
4. **It was measured.** The web build was served locally and driven in a headless Chromium with
   every request logged: **zero requests left the machine** - no font, no CanvasKit, no analytics.
   `test/register_shape_test.dart` additionally fails the build if any source file reaches for an
   HTTP client, a socket, a remote font or `Image.network`.

The only URLs this app ever builds are the `wa.me` and `sms:` links **you** tap, which hand the
message to your own app.

## What it stores, and who can read it

One file in the app's own storage on the device, holding the register and your settings. No
account, no server, no sync, no analytics.

Anyone who can unlock the device - or who holds a full backup of it, or has root on a rooted or
jailbroken device - can read the whole register: household names, addresses, mobile numbers,
payment references, who marked what paid, and the numbers your customers supplied for other
people. Nobody else, because nothing leaves the device.

No identifier ever reaches a log line (there are no log lines) or a filename: exports are copied
to the clipboard, so they go where you paste them and nowhere else.

**There is no automatic backup.** If the device is lost, wiped or reset, the register goes with
it. Take the exports - units, blocks, register and referred contacts as CSV, plus a plain-text
statement per household - and remember to do it.

## Scope and accuracy - what it does NOT do

- **It cannot collect, confirm or verify a payment.** Every "paid" in this app is a named person's
  statement, with their name, the date and the reference against it.
- **It sends nothing.** It prepares a message and opens your own WhatsApp or SMS app. It records
  nothing as sent.
- **It states no refund rule.** This tool has no view on what Philippine consumer-protection law
  requires for unused prepaid services. The cancellation policy is yours to agree with the
  household; the app records which one you applied and keeps the refund outstanding until you mark
  it handed back. **Check the current rules.**
- **It states no e-wallet limit, fee or requirement.** Check those with GCash or Maya.
- **No cross-device sync.** The register is on one device. A second device cannot open it and two
  people cannot keep it at the same time. There is no server to sync with and this app will never
  imply otherwise.
- **The CSV layouts and the `ACS-` reference are this tool's own working formats**, kept in one
  file (`lib/domain/export.dart`, `lib/domain/payment_request.dart`), not a prescribed form and not
  a bank's scheme. Check what your accountant or auditor wants before relying on the headings.
- **The cleaning intervals are your policy, not a standard.** The 90-day default is what this trade
  commonly sells, nothing more. A unit over a kitchen may need 45 days; a guest room may need 180.
- **It is not an accounting package**, not a tax filing tool, not a CRM and not a bookkeeping
  service. Figures are only as good as the entries you record.
- **A unit that has never been cleaned has no due date.** The app will not invent one from the
  install date, and will not let that absence read as "nothing due".

## How the code is laid out

| Path | What is in it |
|---|---|
| `lib/domain/` | Pure Dart, no Flutter import, no device needed. `money.dart` (centavos and both rounding rules), `events.dart` + `canonical.dart` + `chain.dart` (the append-only register and its hash chain), `replay.dart` (**the engine**: paid-for vs delivered, per-unit due dates, every balance), `commands.dart` (what may be appended, and every field name, in one place), `payment_request.dart`, `settings.dart`, `export.dart` (**every layout the tool emits**), `dates.dart`. |
| `lib/data/` | `key_value_store.dart` (the only place that touches device storage) and `register_store.dart` (appends, and rolls an append back if the device refuses to save it). |
| `lib/ui/` | Screens and forms. No arithmetic. |
| `test/` | 106 tests: the money rules, the chain under mutation, the obligation cases, the scheduling cases, the exports, the store's refusal path, the shape of the code itself, and the app driven as a widget. |
| `docs/` | The GitHub Pages explainer. |

### Dependencies

| Package | Why it is here |
|---|---|
| `flutter` | The SDK. |
| `crypto` | `sha256` for the hash chain. Pure Dart, so the chain is tested without a device. |
| `shared_preferences` | The smallest well-known local store that works on every platform this builds for. One JSON document; a database engine would be more moving parts for no gain. |
| `url_launcher` | Opens *your* WhatsApp or SMS app with the prepared message. The app deliberately has no way to send anything itself; if the device refuses to open the app, the link is copied to the clipboard instead and the screen says so. |
| `flutter_lints` | Lint rules, development only. |

No state-management, HTTP, date, i18n or analytics package. State is one `ChangeNotifier` behind an
`InheritedNotifier`. The `cupertino_icons` package a new Flutter project ships with was removed.

## Built alongside

Three Open MSME tools share the constraint that no app can confirm a Philippine e-wallet payment by
itself, and each owns a different part of the problem:

- **this tool** owns **recurring per-unit cleaning subscriptions** - prepaid blocks, per-unit due
  dates, and the obligation a prepayment creates;
- [upi-qrph-collection-board](https://sreenivas-sadhu-prabhakara.github.io/upi-qrph-collection-board/)
  owns the counter-side collection board - one-off payments marked against a QR, and reconciling
  claims against a statement;
- [timed-entry-ticketing-small-attractions](https://sreenivas-sadhu-prabhakara.github.io/timed-entry-ticketing-small-attractions/)
  owns time-slotted admissions - capacity per slot and tickets valid for a window.

## Licence

MIT. See [LICENSE](LICENSE).
