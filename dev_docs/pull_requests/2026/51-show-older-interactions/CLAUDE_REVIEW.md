# Claude review: PR #51 "Add Show older to the interactions feed" (2026-12-30)

**Open** at the time of review (author mdon, head `47137f7`, one commit, based
on `1b7be01`, the tip of `main`). It merges cleanly. Reviewed on a trial merge
into `main`. The fixes below are a separate commit on top of that merge.

## Findings

- **IMPROVEMENT - MEDIUM: the gettext refresh puts the `elixir-autogen` flag back on the hand-maintained anchors (fixed).** `mix gettext.extract --merge` re-flagged `"CRM"` and `"Organizations"` (tab labels) and `"Organization"` (a column label), in the pot and all three `.po` files, and dropped their hand-written references. These msgids are looked up at runtime; a flagged entry is removed together with its last macro call site, and the label would then lose its translation with no warning. AGENTS.md and the pot's own NOTE say to strip the flag after every extract, and `d62ab97` had restored the first two nine days earlier. The PR text calls the diff mechanical, which is how it gets through. The unflagged form is restored, and `i18n_test.exs` now fails when any of the three carries the flag.
- **IMPROVEMENT - MEDIUM: in a project, each load runs one backlink query per row, and Show older raises the row count (not fixed).** `backlinks_for/2` calls `Mentions.list_backlinks/3` for every interaction. That was at most 100 queries plus the plans; after two presses it is 300, and every PubSub refresh of the open tab repeats them. Contact and company pages do not ask for backlinks. The fix is a batched `list_backlinks` in core, which does not have one; querying core's `Mention` schema from here would go around its API.
- **NITPICK: the new `handle_event` clause sat between the SearchPicker comment and the `search_party` clause it describes (fixed).** Moved next to the other feed events.
- **NITPICK: two behaviours the PR describes had no test (fixed).** "A refresh keeps what was loaded" is now part of the PR's own test, and a company-page test covers "another scope starts again from the newest 100".
- **NITPICK: AGENTS.md still described a fixed 100-row feed (fixed).**
- **NITPICK: each press reads the whole feed again, not only the next 100.** Not fixed: it keeps the order right when rows are added, moved or deleted between presses, and a feed deep enough for it to matter is rare.

## Checked, clean

- **Edit on a row only Show older brought in:** the drawer's composer is a new instance that starts at 100, but `load_for_edit/2` reads a missing row by itself (the PR #50 fix) and `owns_row?/2` still decides.
- **Delete, "Log what happened" and a save in the feed instance** all reload with the current size.
- **Plans** are still read apart and never cut; the note counts records only.
- **A read-only viewer (`can_write: false`)** can press Show older; it writes nothing.
- **The last page:** one row past the size is read, so the button goes away exactly when nothing older is left.
- **Attachments** are loaded in a fixed number of queries whatever the size.
- **Translations:** "Show older" is present in et and ru; no msgid was removed.

## Validation

Trial merge as the PR stands: 1158 tests, 0 failures (the 8 failures in the PR
text did not occur here). With the fixes: 1160 tests, 0 failures (four
partitions). `mix precommit` passes. The new tests were run against broken
code: the flag test fails on the PR's own `.pot`/`.po` files, the scope and
refresh tests fail when the size is not reset or not kept.

## Verdict

Mergeable with the fixes. The PR's description matches the code.
