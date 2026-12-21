# Release 0.23.0 — Vibe's re-check of CLAUDE_REVIEW.md

**Author:** Mistral Vibe, 2026-12-21
**Subject:** Independent re-verification of `CLAUDE_REVIEW.md` (Claude, Opus 5.5)
for release 0.23.0, plus the findings it missed and the fixes applied in the
commit that adds this file.
**Tree reviewed:** `ec3f252` (clean), i.e. `8aa8d97` ("Bump version to 0.23.0")
+ the dev_docs reorganization.

## 1. Claude's claims, re-verified independently

All of them held. Method and evidence:

- **Tarball diff.** Fetched `phoenix_kit_crm 0.22.0` from Hex
  (`mix hex.package fetch ... --unpack`) and diffed `lib/`, `priv/`, `mix.exs`,
  `CHANGELOG.md` against the working tree. The library delta is exactly what
  the review says: new `web/edit_header.ex`, the four form LiveViews, one doc
  line in `managed_mirror.ex` (floor 3.11.0 → 3.13.0), the gettext catalogues,
  the `mix.exs` version + floor, and the CHANGELOG entry. Nothing else.
- **No stale fallback references.** `grep -rn "3\.11\|3\.12\|supported?\|
  EditHeader.assigns\|display_name" lib test AGENTS.md README.md mix.exs` —
  the only `3.11/3.12` mentions left are the conformance test's reject list
  and the historical `i18n_test.exs` comment; every `display_name` hit is the
  schemas'/mirror panel's own function, not the removed `EditHeader` one.
  (`EditHeader.supported?/0` and `assigns/4` are gone.)
- **Gettext removal.** No `msgid "Untitled"` / `msgid "Edit %{name}"` remains
  in any catalogue; no lib/test code references those strings outside
  `edit_header.ex`'s moduledoc and its test. The "Organization" column entry
  still carries its bare `#: lib/phoenix_kit_crm/column_config.ex` ref and no
  `elixir-autogen` flag, in the pot and all three `.po` files.
- **The delegation itself.** `deps/phoenix_kit` (3.13.0)
  `PhoenixKitWeb.PageHeading.assign_edit/3` exists with the exact signature
  `EditHeader` now calls; it uses core's own `PhoenixKitWeb.Gettext` backend,
  and core's et catalogue really does carry "Pealkirjata"
  (`deps/phoenix_kit/priv/gettext/et/LC_MESSAGES/default.po:30418`), so the
  reported et wording change is real and comes from core, not from a local
  edit. All four `assign_header` call sites run from `handle_params/3` paths
  (and again after a save), matching core's "call it in `handle_params/3`"
  rule; the candidate-list picking (`pick_name/1`) is preserved and tested.
- **Conformance test.** `@must_admit`/`@must_reject` updated for the 3.13.0
  floor; the moduledoc names `PageHeading` among the floor's provisions.
- **Gate.** `mix precommit` clean here too: compile `--warnings-as-errors`,
  format, credo --strict (no issues), dialyzer (passed, 4 skipped per
  `.dialyzer_ignore.exs`), `deps.unlock --check-unused`, `hex.audit`.
  `mix test`: 1104 tests, 0 failures, 15 excluded on the default seed and
  seeds 1, 42, 99 — combined with Claude's default/0/17/999 that covers
  default, 0, 1, 17, 42, 99, 999, all green.
- **dev_docs reorganization (section 6).** `git grep -nE
  "dev_docs/(design|research|reports)|release-0\.2|7-crm-pages-i18n"` finds
  nothing outside `CLAUDE_REVIEW.md` itself (see finding 3); `find dev_docs
  -maxdepth 1 -type f` returns only `README.md`; the PR #7 merge into one
  folder with two dated review files matches the rules now in `AGENTS.md`.

## 2. Findings

### IMPROVEMENT - MEDIUM — the "CRM"/"Organizations" gettext anchors carry the flag the docs say is stripped (FIXED)

The pot's own NOTE (and `AGENTS.md`'s gettext bullet) state that the
`elixir-autogen` flag is stripped from the `"CRM"` and `"Organizations"`
anchors so the entries survive `mix gettext.merge` even if every
`gettext("CRM")` macro call site is ever removed. The catalogues contradict
that: both entries carry `#, elixir-autogen` plus auto-extracted line refs
(19 refs on "CRM", 1 on "Organizations") in `default.pot` and all three
`.po` files.

History: the NOTE was added in `3cbb889`, when the entries genuinely had the
stripped form (bare `#: lib/phoenix_kit_crm.ex`, no flag). The next
pot-touching commit, `1f82c25`, re-added flag and refs (an extract run
without the re-strip the NOTE asks for), and every commit since has kept
them flagged — the documented protection has not been in place for most of
the file's history. Claude's re-check step 3 verified the "Organization"
*column* entry but not these two *tab-label* anchors, so the drift survived
the release review.

Practical risk today is low (19 live `gettext("CRM")` call sites mean
nothing would be pruned anyway), but the file's documentation and its
content disagree, and the disagreement is exactly the landmine `AGENTS.md`
warns about.

**Fix applied** (in the commit that adds this review): restored the
documented hand-maintained form — bare `#: lib/phoenix_kit_crm.ex` ref (the
tab labels are declared in `lib/phoenix_kit_crm.ex`, lines 62/220/303/367),
no `elixir-autogen` flag — on both entries in `default.pot` and the
en/et/ru `default.po`. No test reads these flags and runtime translation is
unaffected; `mix test` and `mix precommit` were re-run green after the
change. Residual, as the NOTE itself says: the next `mix gettext.extract`
re-adds flag and refs — strip them again. If the maintainer would rather
keep the flagged form, revert this hunk and update the NOTE and `AGENTS.md`
instead; the current state (docs say stripped, files flagged) is the worst
of the three options.

### NITPICK — PR #49's FOLLOW_UP.md to-do was left open (FIXED)

`dev_docs/pull_requests/2026/49-edit-pages-named-by-record/FOLLOW_UP.md`
still lists "delete the fallback once the floor reaches the core with
`PageHeading`" as a to-do, though `8aa8d97` did exactly that. The dev_docs
rules say `FOLLOW_UP.md` records how each finding was resolved. **Fix
applied:** the to-do now records its resolution and names `8aa8d97`.

### NITPICK — the section-6 re-check grep matches the review file itself (not fixed)

`CLAUDE_REVIEW.md` section 6 tells the next agent to run
`git grep -nE "dev_docs/(design|research|reports)|release-0\.2|7-crm-pages-i18n"`
and expect nothing — but the pattern matches `CLAUDE_REVIEW.md`'s own
historical narrative (lines 13, 133, 135, 151). A re-checker running it
literally sees four hits and may chase a non-issue. Not fixed here (each
agent writes only its own file); a future re-check should exclude
`dev_docs/release_reviews/`.

### Observation — the edit-header test now pins core's wording

`edit_header_test.exs` asserts exact strings ("Edit Initech", "Edit
Untitled", "Untitled") that are produced by *core's* gettext catalogue
since the delegation. If core ever rewords its edit titles, this module's
test fails. That is arguably desirable (it surfaces core changes instead of
silently drifting), but the coupling moved from CRM's catalogue to core's
and is worth knowing about.

## 3. Claude's open questions, seconded

- **Delegating to core's catalogue (et "Pealkirjata"):** acceptable, and
  verified that core 3.13.0 actually ships that translation. Consistency
  with core's own edit pages is the right call; CRM keeping its own
  "Nimetu" would fork the wording for no benefit.
- **Missing `v0.21.0`/`v0.22.0` tags:** agree with not back-tagging — the
  published contents are not exact commits (`387cc94` landed five days
  after the 0.22.0 publish), so a tag would point at the wrong tree. Tag
  from 0.23.0 onward.

## 4. Verdict

The release content is exactly what `CLAUDE_REVIEW.md` describes, the gate
is green on seven seeds, and the two documentation drifts found (findings 1
and 2) are fixed in the commit that adds this file. From the review side,
0.23.0 is ready for the maintainer's release steps (publish, then tag) —
per the maintainer's standing rules those steps were **not** run here.
