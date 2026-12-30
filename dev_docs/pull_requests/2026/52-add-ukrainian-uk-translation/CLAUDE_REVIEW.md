# Claude review: PR #52 "Add Ukrainian (uk) translation" (2026-12-30)

**Open** at the time of review (author timujinne, head `4f12de7`, three
commits, based on `46dd0c2`, the tip of `main`), so its head is exactly what a
merge would give. Reviewed and tested there. **Ready to merge: nothing in the
PR needs changing.**

## Findings

- **NITPICK: the Lists page's "Active" tab uses the one-record form (fixed on `main`, not in the PR).** The tab names a set, but `ListsLive` looked up the bare `"Active"`, which is one record's status: "Aktiivne" / "Активный", and «Активний» with this PR. The PR's author named it and left it for a follow-up, since it is a code change. Contacts and Companies already use `pgettext("status filter tab", "Active")` for the same tab, and every locale, `uk` included, has that entry, so the fix is one call and no new msgid. A test covers et and ru.
- **NITPICK: only `uk` is held to a full catalogue (not fixed).** `uk_locale_test.exs` fails on a missing, empty or fuzzy entry; et and ru have no such test, though both are complete today (592 of 592). In practice a new string now needs its Ukrainian text in the same change, while a missing Estonian or Russian one goes unnoticed. AGENTS.md states the `uk` rule. Whether et and ru should follow it is the maintainer's choice.

## Checked, clean

- **Catalogue against `default.pot`:** the same 592 entries, contexts included; none empty or fuzzy; flags match entry by entry, so the hand-maintained `"CRM"`, `"Organizations"` and `"Organization"` carry no `elixir-autogen`.
- **Text:** all entries read against their msgid, with the call site where the English is ambiguous ("Trash" is the button and "Trashed" the state, "Search" is a button, "Name" serves both people and things, "Staff" is one person). Every msgstr keeps its msgid's final punctuation and edge spaces. No Russian-only letters, no words mixing Latin and Cyrillic, one apostrophe style (the one core's `uk` mostly uses). The five entries equal to their msgid are meant to be: "CRM", "Email", "Slug" and two that are only bindings.
- **Plurals:** the header's rule is right for 1, 2-4, 5-20, 11-14, 21 and 112; the forms agree in case where the sentence needs it («торкнеться %{count} підписаних контактів»).
- **`mix gettext.extract` + `gettext.merge`:** 0 new, 0 removed, 592 unchanged, 0 fuzzy for `uk`. The refresh re-adds the anchor flags in every locale, as AGENTS.md warns.
- **Other places that list the locales:** none missed in `lib`, `test`, `config`, `README.md` or the JS bundle. Core ships `uk` too.
- **Built-in party roles** are seeded without names, so they read in Ukrainian on existing installs.

## Validation

PR head: 1168 tests, 0 failures (15 excluded, `:requires_catalogue`);
`mix precommit` passes, dialyzer and `hex.audit` included, which the PR had not
run. The pages were not opened in a browser.

`main` with the Lists fix: 1161 tests, 0 failures; `mix precommit` passes.
