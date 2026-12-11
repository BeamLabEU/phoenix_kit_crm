# Claude review — PR #49 "Name the company, contact, list and party-role edit pages by their record" (2026-12-11)

**Open** at the time of review (author mdon, head `75594a3`, one commit, based
on `5b3967a` — two commits behind `main`). Not merged by this review. Read:
the four form LiveViews' header code and where it is called, the test and
`Test.Layouts` changes, the catalogue diffs; and, for the convention it
follows, core's `PhoenixKitWeb.PageHeading`, the `page_heading` attr and
header markup in `LayoutWrapper`, and the admin `on_mount` that clears the
heading on a patch (`phoenix_kit` checkout, commit `4f4479896`). Tried: a
merge into `main` in a scratch worktree and, uncommitted, in the working tree
(aborted afterwards) with the touched test files run on it.

## Findings

- **BUG - MEDIUM: on every published core the edit page loses its only link to the record.** `page_heading` is not in a released core. It landed in `phoenix_kit` after `v3.11.0` (`4f4479896`, under the CHANGELOG's "Unreleased"); 3.11.0 is the newest version on Hex, this module's floor, and what `mix.lock` resolves. On it the layout ignores `page_heading` / `page_heading_path`, so after this PR the header reads `CRM / Companies / Edit Initech` with nothing to click for Initech — and the record crumb the PR removes was the only way from the edit page to the record: Cancel goes to the list (`Paths.companies()`, `Paths.contacts()`, `Paths.lists()`), and `Paths.company/1`, `Paths.contact/1` and `Paths.list_members/1` appear in each form exactly twice, the crumb and the redirect after a save. Open a company, press Edit, change your mind: the browser's back button is what is left. The description's "on a core without `page_heading`, the header shows "Edit \<name\>" as before" is half of it — the title was "Edit" before, beside a linked `<name>` crumb. The suite cannot see this: `Test.Layouts` now renders `page_heading` itself, so the tests run against a stand-in for unreleased core, not the locked one. **Not fixed here (the PR is open). Wanted before or with the merge:** detect core's support (`Code.ensure_loaded?(PhoenixKitWeb.PageHeading)` — the module arrives in the same core commit as the layout attr) and, without it, keep today's header: the record crumb and the "Edit" title. One test per branch. The alternative is to hold the PR until core ships and raise the floor to that release, which costs every host a core upgrade for a header change.
- **IMPROVEMENT - MEDIUM: one rule, written four times, beside core's own.** `header_name/1` is copied into `CompanyFormLive`, `ContactFormLive` and `ListFormLive`, with a fourth variant inline in `PartyRoleFormLive.header_titles/2`, and each form repeats the `page_title` / `page_heading` / `page_heading_path` triple. Core already has this as `PhoenixKitWeb.PageHeading.assign_edit/3` and `display_name/1` (which trims the name; the copies show it untrimmed). The contact copy also re-implements `Contact.display_name/1` (name, else email) with a different last resort ("Untitled" against the schema's "Unnamed"). One small module here — say `PhoenixKitCRM.Web.EditHeader.assign/4`: socket, name, record path, the record's crumb for cores without the heading — would hold the rule once, delegate to core where core has it, and be the single home for the detection in the finding above.
- **NITPICK: "Untitled" is unreachable for these four records.** Company, contact and list names are `validate_required`, and `PartyRoleTypes.name/1` falls back to the key. The fallback and its three translations are harmless; noted so nobody goes looking for the record that shows it.
- **NITPICK: the branch is two commits behind `main`** (`387cc94`, `07ab9fb`), and both sides rewrote all four catalogues. Checked rather than assumed: the merge is textually clean and the merged catalogues are sound — 583 msgids in each file, no conflict markers, no `fuzzy`, `main`'s newer msgids kept, "Edit %{name}" and "Untitled" translated in `et` and `ru`, the only duplicate msgids ("Active", "Inactive") being the two `main` already has. `mix.lock` and the three test files `main` added are untouched by the merge.

## Checked, clean

- **Set in `handle_params/3`, in all four forms.** Core's admin `on_mount` clears `page_heading` and `page_heading_path` on every `handle_params` after the first, so a heading assigned in `mount/3` would vanish on the first patch. None of the four forms patches itself, and each assigns the heading where the record is loaded.
- **A save that stays on the form** (the partial-save paths in the company and contact forms) calls `assign_header/2` again with the saved record, so a renamed record is renamed in the header and the tab.
- **The party role has no page of its own**, so it gets a heading without a path — core renders that as plain text with the full title read out to a screen reader.
- **"Edit" and its translations stay**: the msgid is still used by the row actions; only "Edit party role" loses its call site and is dropped from the catalogues.
- **Tests on the merge:** the four touched LiveView test files plus `i18n_test` and `company_form_live_test`, 80 tests, 0 failures, against the locked core (where, per the first finding, they prove the assigns and not the header).

## Verdict

Mergeable once the first finding is settled; the second is the natural place to settle it. Nothing in the diff is wrong for a host on the core that carries `page_heading` — the problem is that no host can install that core yet.

## Follow-up (2026-12-11, merged with the fix)

The maintainer asked for the merge with the first finding fixed. Done in the merge commit:

- **The record link survives on every core.** `PhoenixKitCRM.Web.EditHeader.assign_edit/4` holds the rule once. With `PhoenixKitWeb.PageHeading` loaded it assigns what the PR assigned (heading, heading path, "Edit \<name\>", the trail stopping at the list). Without it, it keeps the header `main` had: the record as the last, linked crumb and the title "Edit". A record with no page of its own (a party role) has no crumb to keep, so its title is "Edit \<name\>" on both.
- **The four copies are gone** (second finding): the three `header_name/1` and `PartyRoleFormLive.header_titles/2` are replaced by calls to the helper; the name is trimmed, as core's is. Core's `assign_edit/3` is deliberately not called — it does not exist on the floor, and the strings are in this module's catalogue.
- **Tests.** `edit_header_test.exs` covers both cores through the pure `assigns/4`, whichever core the suite runs on, plus the name rule and the `et` / `ru` strings. The four LiveView tests assert the branch `EditHeader.supported?/0` picks, so on the locked core they now prove the fallback end to end (the linked record crumb, "Edit", no heading), and on a core with `page_heading` what the PR's tests proved.
- **Catalogues** re-extracted for the moved call sites: source references only. The extractor re-flagged the hand-maintained "Organization" column label as `elixir-autogen`; the flag was stripped again and its `column_config.ex` reference restored, per AGENTS.md.
