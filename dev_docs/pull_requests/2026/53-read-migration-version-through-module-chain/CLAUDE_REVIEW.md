# Claude review: PR #53 "Read the migration version through core's ModuleChain" (2026-12-31)

**Open** at the time of review (author mdon, head `a7a427b`, one commit on
`9170a6a`, the tip of `main`). **The code is right. Do not merge until core
releases `ModuleChain`**, and raise the floor in the same push. Core PR #1162
is merged on core's `main`; the newest core on Hex, 3.14.1, does not have it.
Nothing is fixed here: every finding is about the PR's own lines or waits for
that release.

## Findings

### BUG - HIGH if merged now: the module needs a core that is not released (open)

The requirement stays `>= 3.14.1`, and on 3.14.1 the whole chain, not only the
version reader, calls a module that is not there. `mix compile
--warnings-as-errors` fails. A host would compile with warnings; core would
then report the CRM's version as unreadable and write no migration for it, so
a new install gets no upgrade to V11 and an old one stays where it is. The PR
says it waits for the release.

To do with the merge:

1. `mix.exs`: the floor, and the comment above it.
2. `mix.lock`: core at the new floor.
3. `test/core_pin_conformance_test.exs`: the moduledoc, `@must_admit`,
   `@must_reject` (add 3.14.1 and whatever else is now below the floor), the
   test's name and its message.
4. The places that name 3.14.1 as the floor: `AGENTS.md` (Overview, Managed
   mirrors), `README.md` (the managed-organization option),
   `lib/phoenix_kit_crm/managed_mirror.ex`.
5. The test tag, next finding.

### IMPROVEMENT - MEDIUM: `:needs_unreleased_core` protects nothing here (open)

The tag suits a test of one new thing while the rest of the suite runs on the
released core. Here `test_helper.exs` itself runs the chain before any test. On
Hex 3.14.1 that raises, the helper prints "Could not connect to test database"
and drops every integration test, tagged or not. On a core that has
`ModuleChain` the tag only keeps the eleven new or changed tests out of the
default run. Remove both tags and the `test_helper.exs` block when the floor
moves; left in, those tests never run and nothing says so.

### NITPICK (open)

- **The rollback here drops nothing.** The new comment in `migrations_test.exs`
  (and the PR text) says a wrong 0 leads to "a migration whose rollback drops
  the tables". That is true of other modules. The CRM's `down/1` only removes
  the marker, and `migrations_test.exs` pins that. A wrong 0 here costs a
  needless migration and, on rollback, the version marker. Raising is still
  right.
- **`AGENTS.md`, "Database & migrations", does not mention `ModuleChain`.** One
  line would keep the next version from bringing back a private guard: read the
  marker, validate the prefix and guard constraints through it.

## Checked, clean

- **The SQL is the same.** Old and new `up_statements/1` compared for three
  prefixes: 72 statements each, equal except for the dollar tag (`$pk_guard$`
  for `$$`) in the 9 guarded constraints. `down_statements/2` is identical.
- **The version is the same.** Old and new readers run side by side on a
  scratch schema: no table, no comment, eight comment forms, an empty comment,
  and an installed database all agree.
- **The two intended differences.** With the repo down, the old reader answered
  0 and the new one raises `UnreadableError`. An invalid or upper-case prefix
  raises `ArgumentError`; core's own install refuses the same prefixes.
- **Raising is safe for the callers.** Core's `Migrations.Modules` reports it as
  an error, `Repair` answers `:unknown`. Nothing in this package calls the
  reader outside the tests.
- **No leftovers.** No other user of the removed helpers.

## Validation

On fresh scratch databases, in worktrees of `a7a427b`:

| Core | What | Result |
|---|---|---|
| `main` (`bac482e70`) | whole suite in two halves, `--include needs_unreleased_core` | 1171 tests, 0 failures (15 excluded, `:requires_catalogue`) |
| `main` (`bac482e70`) | `mix precommit`, run with `MIX_ENV=test` | compile, unused deps, `hex.audit`, format and credo pass; dialyzer exits 2 on `test/support` only (ExUnit is not in the PLT, and the dev env does not compile those files), nothing in `lib/` |
| Hex 3.14.1 | `mix compile --warnings-as-errors` | fails, `ModuleChain` undefined |
| Hex 3.14.1 | `mix test` | 231 tests, 10 failures (955 excluded) |

The seven `SchemaOwnerGuard` failures the PR lists as local to the author's
machine do not happen here.

Not run: `mix precommit` in the dev env (the PR reports it passes), and a role
with no privilege on the table (`ModuleChain` reads `pg_class`, which lists
tables regardless).
