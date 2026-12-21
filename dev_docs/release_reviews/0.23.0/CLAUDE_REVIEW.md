# Release 0.23.0 — report and review of changes since Hex 0.22.0

**Author:** Claude (Opus 5.5), 2026-12-21
**Base:** Hex `phoenix_kit_crm` 0.22.0 (published 2026-12-06). Git has no
`v0.21.0` / `v0.22.0` tags; the 0.22.0 contents were committed afterwards in
`387cc94`. "Since the last release" was therefore established by unpacking the
Hex tarball (`mix hex.package fetch phoenix_kit_crm 0.22.0 --unpack`) and
comparing `lib/`, `priv/`, `mix.exs` and `CHANGELOG.md` against the working
tree, not by a tag range.
**Working tree at:** `fb80614` + the uncommitted changes listed below.
**Commits:** `8aa8d97` ("Bump version to 0.23.0": everything in sections 2–3) and the
following commit, which moved this file here from
`dev_docs/pull_requests/2026/release-0.23.0/` with the dev_docs reorganization
(section 6). Pushed to `main`.
**Not done:** `mix hex.publish`, tag `v0.23.0`.

## 1. What changed in the library since 0.22.0

The tarball diff found exactly one library change: PR #49 (merge `5844c62`),
"edit pages named by their record" — new `lib/phoenix_kit_crm/web/edit_header.ex`,
the four form LiveViews (`company_form_live`, `contact_form_live`,
`list_form_live`, `party_role_form_live`) and the catalogues. Everything else in
`fb80614`'s history after 0.22.0 is tests (`varchar_length_test.exs`, the CSP
lint, form tests), review docs, and `mix.lock` upgrades (`fb80614`). `mix.exs`
was byte-identical to the published one.

PR #49 shipped with a fallback for cores without `page_heading` (no released
core had it then). Its `FOLLOW_UP.md` recorded the to-do: delete the fallback
once the floor reaches the core that carries `PhoenixKitWeb.PageHeading`.
Core 3.12.0 shipped it ("Edit pages show the record name in the header" in its
CHANGELOG), and 3.13.0 has it at `deps/phoenix_kit/lib/phoenix_kit_web/page_heading.ex`.

## 2. Changes made in this release

### Core floor 3.11.0 → 3.13.0

- `mix.exs`: `pk_dep(:phoenix_kit, ">= 3.13.0 and < 4.0.0")`, comment names
  `PageHeading` as the newest thing the floor provides. `mix.lock` already held
  3.13.0 (`fb80614`); `mix deps.get` changed nothing.
- `test/core_pin_conformance_test.exs`: must-admit `3.13.0 3.13.1 3.14.0 3.99.9`,
  must-reject now includes `3.11.0 3.12.0 3.12.9`.
- Docs that named the floor: `AGENTS.md` (Depends on, Managed mirrors),
  `README.md` (managed-organization paragraph; install example `~> 0.20` → `~> 0.23`,
  which was also stale), `ManagedMirror` moduledoc.
- Core 3.13 CHANGELOG read for module-facing breakage: none affecting CRM.
  Checked specifically: `PhoenixKit.Console` deprecation (not used here);
  `data-confirm` now opens core's dialog (CRM uses plain `data-confirm` in 10
  places — they get the kit dialog, no code change needed); new optional
  callbacks `console_items/0`, `sign_in_methods/0` (not implemented, optional);
  disabled-module redirect (core-side). `mix compile --warnings-as-errors` and
  dialyzer are clean against 3.13.0.

### `EditHeader` simplified to delegate to core (the PR #49 follow-up)

- `PhoenixKitCRM.Web.EditHeader.assign_edit/4` now calls
  `PhoenixKitWeb.PageHeading.assign_edit/3` for `page_title` / `page_heading` /
  `page_heading_path`, then assigns `page_crumbs`. Kept on top of core: a name
  may be a list of candidates (contact: name, then email) — `pick_name/1`.
- Removed: `supported?/0`, `assigns/4` (both branches), `display_name/1`, and
  the module's own `gettext` use.
- Call sites unchanged except comments that described the fallback.
- **Visible difference:** "Edit %{name}" and "Untitled" now come from core's
  catalogue. en/ru identical to ours; et "Edit %{name}" identical ("Muuda"),
  et "Untitled" changes "Nimetu" → core's "Pealkirjata". "Untitled" is
  unreachable for these four records (names are required; party roles fall
  back to the key), per the PR #49 review.
- Catalogues: the two msgids and the `edit_header.ex` source refs removed by
  hand from `default.pot` and the en/et/ru `.po` files. `mix gettext.extract`
  was run, then reverted, because it re-flags the hand-maintained "Organization"
  column label as `elixir-autogen` and drops its `column_config.ex` ref (the
  AGENTS.md landmine); the hand edit avoids that. Other line refs are stale by
  a line or two in the four form files — cosmetic.

### Tests

- `edit_header_test.exs` rewritten against the socket (heading, link, crumbs,
  candidate picking, "Untitled" fallback, `pick_name/1`).
- The `if EditHeader.supported?() … else …` branches removed from
  `list_form_live_test`, `contact_show_live_test`, `company_show_live_test`,
  `party_roles_settings_live_test`; the page_heading branch is now asserted
  unconditionally.
- `test/support/test_layouts.ex` still renders `page_heading` itself (a
  stand-in for core's layout). Left as is; it matches core's markup for the
  ids the tests use.

### Release prep

- `@version` 0.22.0 → 0.23.0 (minor: the floor raise drops core 3.11/3.12 hosts).
- `CHANGELOG.md` entry `## 0.23.0 - 2026-12-21` (Changed: pin; edit pages).
  The edit-page entry is new to the changelog: PR #49 was merged after 0.22.0
  and never announced.

## 3. Verification

- `mix precommit`: compile `--warnings-as-errors`, format, `credo --strict`
  (no issues), dialyzer (passed; 4 skipped by `.dialyzer_ignore.exs`, as before),
  `deps.unlock --check-unused`, `hex.audit` — all clean.
- `mix test`: 1104 tests, 0 failures, 15 excluded (`:requires_catalogue`, as
  before) on the default seed and seeds 0, 17, 999.

## 4. For a re-checking agent

1. `mix hex.package fetch phoenix_kit_crm 0.22.0 --unpack` and diff `lib/ priv/
   mix.exs` against the tree — confirm the only library delta is PR #49 plus
   this release's edits.
2. `grep -rn "3\.11\|3\.12\|supported?\|EditHeader.assigns\|display_name" lib test AGENTS.md README.md mix.exs`
   — only the conformance test's reject list and the `i18n_test.exs` comment
   saying the Settings overview arrived in core 3.11 (historical, correct)
   should remain.
3. `grep -n 'msgid "Untitled"\|msgid "Edit %{name}"' priv/gettext -r` — none;
   the "Organization" entry still carries `#: lib/phoenix_kit_crm/column_config.ex`
   and no `elixir-autogen` flag.
4. `mix precommit && mix test` (seeds as in AGENTS.md).
5. Open questions worth a second opinion:
   - Is delegating to core's catalogue (et "Pealkirjata") acceptable, versus
     keeping CRM-owned strings? Chosen for consistency with core's edit pages.
   - Missing tags `v0.21.0` / `v0.22.0`: the commits that equal those releases
     are not exact (0.22.0's content landed in `387cc94` five days after
     publish), so they were not back-tagged. The maintainer may want to.

## 5. Remaining release steps (maintainer)

`mix hex.publish --yes`, then tag
`v0.23.0` (form of the newest tag, `v0.20.0`) and push the tag.

## 6. Follow-up: dev_docs reorganized to core's layout (second commit)

Asked by the maintainer after the release prep. Core's rules
(`phoenix_kit/AGENTS.md` "dev_docs", `phoenix_kit/dev_docs/README.md`) were
copied into a new `AGENTS.md` "dev_docs" section and `dev_docs/README.md`, and
the existing documents moved with `git mv`:

- `pull_requests/2026/release-0.20.0/` → `release_reviews/0.20.0/`; this file
  → `release_reviews/0.23.0/`.
- PR #7 had two folders (`7-crm-pages-i18n`, `7-localize-crm-pages-and-reorder-tab`),
  both Claude reviews of the same PR: merged into the second (slug of the PR
  title); the May review is `CLAUDE_REVIEW.md`, the July one
  `CLAUDE_REVIEW_2026-07-31.md`, `FOLLOW_UP.md` kept.
- `reports/2026-10-23-prelive-review.md` → `reviews/2026-10-23-prelive/CODEX_REVIEW.md`
  (no author line; attributed to Codex because it summarises the per-PR
  `CODEX_REVIEW.md` files of #43–#45 — core's "several PRs at once" rule).
- `design/*`, `research/*`, `reports/2026-10-16-crm-feature-assessment.md` →
  `plans/` with dated, hyphenated names (dates from the document's own Date
  line, else the commit that added it). Core has no research folder; putting
  research under `plans/` is a choice, written into the rules.
- The loose brief → `handoffs/2026-11-15-brief-core-account-links-in-crm.md`.
- Links fixed in other reviews, the moved plans, `CHANGELOG.md` (an old entry's
  path) and `AGENTS.md`; every relative link under `dev_docs/` resolves.

Re-check: `git show --stat HEAD` (all `R` renames plus link edits), then
`git grep -nE "dev_docs/(design|research|reports)|release-0\.2|7-crm-pages-i18n"`
should find nothing, and `find dev_docs -maxdepth 1 -type f` only `README.md`.
