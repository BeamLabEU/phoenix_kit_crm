# Claude review: PR #54 "Use core's shared pieces: migration reader and components" (2026-12-31)

Author mdon, head `e36f3ac`, three commits on `5bc8fdc`. It carries PR #53
(closed, folded in); that part is reviewed in
`../53-read-migration-version-through-module-chain/`. Reviewed merged into
`main`, after #52 and after the core floor went to 3.15.0, the release that has
`ModuleChain`, `cursor_pager` and the plain `stat_card`. The fixes are in the
commit after the merge.

## Findings

- **BUG - MEDIUM: hovering an event's time shows the wrong time zone (fixed).** The Events tab keeps its absolute time on the row's `title`, in the viewer's zone. `<.time_ago>` has a `title` of its own, in the site's zone, and the inner one wins. The PR text says the row's title still serves. The time now lets the pointer through, so the row's title shows; a test pins it.
- **BUG - MEDIUM: the gettext refresh flags the hand-maintained anchors again (fixed).** "CRM", "Organizations" and "Organization" got `elixir-autogen` back in the pot and in en, et and ru. `i18n_test.exs`, added with PR #51's review, fails on it. Refreshed again and stripped.
- **BUG - MEDIUM, only together with #52: seven msgids this PR removes stay in `uk` (fixed).** `uk_locale_test.exs` wants exactly the pot's msgids. Merged with `mix gettext.merge`: 7 removed, 0 new, 0 fuzzy.
- **IMPROVEMENT - MEDIUM: an old event reads "214d ago" (fixed).** The removed `relative_time/2` gave the date after 30 days. `<.time_ago live>` gives the date from a week back, in the page's language, and keeps an open tab current. The server's text still shows until the hook mounts.
- **IMPROVEMENT - MEDIUM: `:needs_unreleased_core` (fixed).** Both tags and the `test_helper.exs` block are gone now that the floor has `ModuleChain`; the eleven tests run by default.
- **NITPICK (fixed):** the event pager had no way to the first or last page of a long history (`ends`); the import report laid six tiles on seven columns when no row had failed to save; the comment about a rollback that drops tables, which the CRM's does not; `AGENTS.md` did not say the chain runs on `ModuleChain`.
- **NITPICK (not fixed):** the list members pager now spreads Previous and Next to the edges of the table. That is core's layout for every list.

## Checked, clean

- `Values.presence/1` and `Values.blank_to_nil/1` give what the private copies gave for `nil`, `""`, blanks and text. The copies the PR leaves alone do differ from core's.
- The pagers send the same events, and the component's `target` is set.
- The words that left this module's catalogue ("Previous", "Next", the relative times) are translated in core for et, ru and uk.

## The PRs merged since 0.24.0, against core 3.15.0

- **#51 (Show older):** works unchanged. Core's `<.load_more>` can now page without a total, but it has no line for "Showing the newest N interactions", so the note stays as it is. Core still has no batched `list_backlinks`, so the one query per row noted in that review stands.
- **#52 (Ukrainian):** needs nothing beyond the seven msgids above.

## Validation

Core 3.15.0 from Hex: 1183 tests, 0 failures (15 excluded,
`:requires_catalogue`), in three parts. `mix precommit` passes. The pages were
not opened in a browser.
