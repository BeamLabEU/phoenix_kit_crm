# Release 0.24.0: review of the changes since Hex 0.23.0

**Author:** Claude (Opus 5.6), 2026-12-28
**Base:** tag `v0.23.0` (`d62ab97`). The published 0.23.0 tarball was unpacked
and compared with the tag: every shipped file is identical.
**Reviewed at:** `3f60561` + the uncommitted changes listed below.
**Not done:** commit, push, `mix hex.publish`, tag `v0.24.0`. A second review
comes first.

## 1. What changed since 0.23.0

- PR #50 (`4d29db8`) and its review fixes (`3f60561`): V04 replay guard, schema
  prefix on sibling tables, CSV import, capped feeds, contact form, permanent
  delete, list overlap, Role Access texts. Reviewed on its own in
  `dev_docs/pull_requests/2026/50-migration-replay-import-feeds-admin-pages/`.
- Core floor 3.13.0 → 3.14.1 (`76ce980`, `e27d833`) and the dependency lock
  (`be71b13`, `4b25bdb`).
- `JSON` in place of `Jason` in the test config (`5c1c83b`); `lib/` uses neither.

## 2. Found in this review and fixed (uncommitted)

- **BUG - MEDIUM: a malformed CSV was reported as having no email column.** `Import.csv_email_column?/1` (new in PR #50) parsed the whole file and answered `false` on any parse error, so one unclosed quote far below a correct header gave "No email column found". It now reads only the header row, which also saves parsing the file twice.
- **BUG - MEDIUM: the generated list slug stopped at the first letters (before PR #50 too).** The new-list form shows the generated slug in its input, and the next change posts it back as if typed. Typing "Newsletter" saved whatever the slug was at the first change event. `ListFormLive` now remembers the generated value and generates it again; a typed or stored slug is kept.
- **BUG - MEDIUM: a retry after a failed time entry could lose the meeting.** When a new, backdated meeting saves but its ledger write fails, the composer stays open on the saved row. With 100 newer rows in the feed the row was not found on retry and the save failed with the generic error. The composer now keeps its own copy (`editing_row`), as an ordinary edit does.
- **IMPROVEMENT - MEDIUM: Edit on a row deleted before the drawer opens** (left open in PR #50's review) opened a silent empty form. It now says the interaction no longer exists (en, et, ru).
- **NITPICK: an edit in a project wrote the metadata back from the feed's copy.** The rest of the edit is built on a fresh read; the metadata now is too.
- **NITPICK: `SidebarBootstrap`'s moduledoc and `AGENTS.md`** did not name `enable_system/0` as a caller.

Each of the first four has a test that fails on the code before the fix. The
metadata change has none of its own.

## 3. Looked at, left as is

- `delete_trashed/1` checks the status on a read, not in the DELETE; the window is milliseconds (PR #50's review).
- List slugs: a name near 255 characters in another script can romanize to more than 255 and is refused with an error on the slug field, which the user can shorten.
- An Excel file starting with a `sep=;` line is refused with the "No email column" message. Excel does not write that line itself.
- `enable_system/0` refreshes the role subtabs on the node that handled the switch; other nodes get them on restart, as with `set_enabled/3`.
- Dialyzer's 4 skipped entries are the ones already in the ignore file.

## 4. For the second reviewer

- **Behaviour changes for hosts:** the raised core floor; `:member_added` no longer fires during an import (`:members_imported` does); the contact and company feeds are capped at 100 records.
- **V04 guard (`migrations.ex`):** it stops future replays. A host that already replayed the chain with a custom `client` role has had its holders renamed to `customer`; nothing here undoes that.
- The version is a minor bump for the floor raise and the new event.
- The CHANGELOG date is today's; correct it if the publish happens later.

## 5. Verification

- `mix precommit` (compile with warnings as errors, format, `credo --strict`, dialyzer, unused deps, `hex.audit`): passes.
- `mix test`: 1156 tests, 0 failures, 15 excluded (they need the catalogue's tables), on two seeds.
- Gettext: 589 messages, none missing, fuzzy or untranslated in et and ru.

## 6. Release steps left

Commit and push, `mix hex.publish --yes`, then tag `v0.24.0` and push the tag.
