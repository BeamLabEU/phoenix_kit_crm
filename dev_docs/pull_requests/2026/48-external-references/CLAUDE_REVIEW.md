# Claude review — PR #48 "Add external references on companies and contacts (V11) and carry catalogue supplier contacts in the import" (2026-12-11)

Merged as `eb32fbc` (author mdon; the merge carries Codex's fixes — the atomic
apply, code-point lengths, the single existence query — see `CODEX_REVIEW.md`).
Read: `migrations.ex` (V11 and `down/1`), `external_ref.ex`, the two schemas
and contexts, `company_api.ex`, all of `catalogue_import.ex`, the four
LiveView edits, the tests' setup; and, for the contract the import leans on,
`phoenix_kit_catalogue`'s `SupplierContact` schema. Not re-read:
`expected_schema.ex` line by line (generated; checked that it carries the V11
index and CHECK for both tables and that `expected_schema_test` runs), the
gettext catalogues. Reviewed after the fact, against today's tree.

## Findings

- **IMPROVEMENT - MEDIUM: the contact half of the UI shipped without a test.** The PR adds the same two inputs to `ContactFormLive` and the same field to `ContactShowLive` as it does for companies, each as its own copy of the markup and its own `external_ref_label/1`, but only the company form and page are exercised (`company_form_live_test`, `company_show_live_test`). A typo in the contact copy — a field named `external_ref`, a dropped `:if` — would pass the suite. **Fixed:** `contact_form_live_test` gets the twin: the pair is saved from the form with the source lowercased, shown on the contact page as `lab2: 42`, a second contact with the same pair is refused on the form (and not inserted), and an id without a source is a form error rather than the CHECK raising.
- **NITPICK: a rerun never carries contacts the catalogue gained later.** A supplier already stamped is `already-linked` and skipped before its primaries are read, so the carry happens once, at the first import. That is the backfill's contract (the moduledoc says "idempotent"), and the catalogue is the place those contacts are edited afterwards; recorded so nobody expects a sync.
- **NITPICK: dry-run and apply can disagree on a shared match.** `claimed_elsewhere?/5` runs only with `--apply`, so a dry run reports `matched-by-email` for a row that apply will report as `claimed-by-other`. This predates the PR (the pre-merge `cond` had the same `apply? &&`); the new `finish_row/7` keeps it. Left — the apply report is the one acted on.
- **NITPICK: `lab2` as the form's placeholder and the docs' first example.** It reads as one integrator's system name in a library other hosts install (PR #45 took a host's module name out for the same reason). A placeholder is an example, not behaviour, and four tests quote it; left for the author.

## Checked, clean

- **V11 replays.** `ADD COLUMN IF NOT EXISTS`, `guarded_constraint/4`, `CREATE UNIQUE INDEX IF NOT EXISTS`, run after V10 in `up_statements/1`; `down/1` still only re-stamps. The index is created in the table's schema under a prefix (the name is unqualified, the table is not).
- **An id needs a source, three ways.** The changeset (`validate_source_present/1`), the CHECK, and `check_constraint/3` named `"<table>_external_source_check"` from `changeset.data.__meta__.source` — which is the constraint name V11 writes for both tables. The partial unique index maps to an error on `:external_id`.
- **No lost update from an open form.** The edit forms post both fields, but Ecto diffs against the struct the form loaded: a reference a sync wrote meanwhile is not blanked by a save that left the fields empty.
- **Normalization agrees on both sides.** The changeset trims and lowercases the source and trims the id (`update_change/3` drops a change that normalizes back to the stored value); the lookups go through the same `normalize_source/1` / `normalize/1`, integers included.
- **`external_*` is not castable from anywhere new.** The only callers handing attrs to the two changesets are the forms, the mirror (its own field map) and the importers (explicit maps); the CSV list import builds its attrs by name.
- **The import's transaction.** The source row is locked and its stamp re-read; the company is re-read `FOR UPDATE` before blanks are computed; a raise anywhere rolls the company, role, contact, membership and stamp back together and `process_row/5` turns it into an `ERROR` row. `Companies.create_company/1`, `update_company/2`, `Contacts.create_contact/1` and `PartyRoles.grant_role/2` broadcast nothing, so nothing is announced from inside the transaction; `member_joined` goes out after the commit. Two rows matching one company serialize on the company's row lock, with no lock cycle (source row, then company, in both).
- **`is_primary: true` on the carried membership** is the contact's primary company (`Contacts.primary_membership/1`), not a per-company flag — the same value `set_primary_company/4` writes.
- **One primary per kind is the catalogue's guarantee** (a partial unique index and trimmed values in `SupplierContact.changeset/2`), so `Map.new/2` over the unordered rows cannot pick between two, and the name comparison in `carry_person/2` does not meet stray whitespace.
- **Code-point lengths** are on every `varchar` field of both schemas since `5b3967a`, with `varchar_length_test`; `fits?/3` reads the same changesets the insert uses.
- **`CompanyApi`** adds the pair to a payload already gated on the CRM permission.

## Gate

`mix precommit` clean (format, `compile --warnings-as-errors`, credo `--strict`, dialyzer with the repository's ignore list, `hex.audit`). `mix test`: 1098 tests, 0 failures, 15 excluded (`:requires_catalogue`).
