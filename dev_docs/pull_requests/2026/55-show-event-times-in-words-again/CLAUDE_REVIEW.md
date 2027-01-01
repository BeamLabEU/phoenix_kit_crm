# Claude review: PR #55 "Show event times in words again, with core's long time ago" (2027-01-01)

Author mdon, head `123a61d`, one commit on `03d972a`. **Open, not merged**, and
it has to stay open for now: it depends on core PR
[BeamLabEU/phoenix_kit#1173](https://github.com/BeamLabEU/phoenix_kit/pull/1173),
itself open and in no release (3.15.0 is the newest core on Hex). Reviewed
merged locally into `main` (`85c6509`, no conflicts), against core 3.15.0 and
against core #1173 (`4efc7c8`).

The change is right and can go in once core ships the attribute, together with
the first finding. Nothing was changed on the PR branch.

## Findings

- **BUG - HIGH if merged before the core release: `main` stops compiling under the gate (open).** Core 3.15.0 has no `style` on `<.time_ago>`, so `mix compile --warnings-as-errors`, the first step of `mix precommit`, fails: `undefined attribute "style" for component ...time_ago/1` (`events_component.ex:147`). The PR says so itself and asks to be merged after the release.
- **IMPROVEMENT - HIGH: the core floor has to move with it (open, needs the release number).** The PR leaves `>= 3.15.0 and < 4.0.0` in `mix.exs`. A host on 3.15.0 would still satisfy it, and would get the warning and the short "5m ago" (the page does not crash; the unknown attribute is ignored). Raise the floor to the release that carries #1173, in `mix.exs`, its comment, `mix.lock` the two places `AGENTS.md` names it, and `README.md`.
- **IMPROVEMENT - MEDIUM: `:needs_unreleased_core` is dead weight once the floor moves (open).** Same case as PR #53 and #54. With the tag and the `test_helper.exs` block left in, the only test of this change never runs by default. Remove both in the change that raises the floor.

## Checked, clean

- The server's text and the hook's agree: `data-style="long"` reaches `Intl.RelativeTimeFormat` as `style: "long"`, so "5 minutes ago" does not turn back into "5 min. ago" when the hook mounts.
- The long texts are translated in core's et, ru and uk, in every plural form.
- From a week back the date still shows after the hook mounts, so the "214d ago" finding of PR #54 does not return.
- `pointer-events-none` and the row's title (the viewer's zone) are untouched.
- The new test's five minutes and five seconds leave 55 seconds before the text would change, so a slow run does not break it.

## Validation

| Core | What | Result |
|---|---|---|
| #1173 | whole suite, `--include needs_unreleased_core`, in five parts with a database each | 1184 tests, 0 failures (15 excluded, `:requires_catalogue`) |
| #1173 | the steps of `mix precommit`, run one by one in the test env | all pass: compile with warnings as errors, unused deps, `hex.audit`, format, credo (no issues), dialyzer (with `:ex_unit` added to the PLT, which the test env needs for `test/support`) |
| 3.15.0 | `mix compile --warnings-as-errors` | fails, the first finding |
| 3.15.0 | `events_tab_live_test.exs` with the tag included | 4 tests, 1 failure: the new test, as expected |

The seven `SchemaOwnerGuard` failures the PR reports from a shared machine did
not happen here. The page was not opened in a browser.

## Second look, same day: core #1173 merged, its formats moved to beamlab_countries 2.2.1

Core #1173 is merged, still unreleased (`main` is at 3.15.0, `5716b03`). Of its
four parts, only the number and money formatting moved: `Number.format_money/3`
and `Number.separators/1` now read `BeamLabCountries.Formats`. The long time-ago
did not. `beamlab_countries` 2.2.1 has no relative time, and core `main` keeps
`<.time_ago style="long">` and the hook's `data-style` as they were reviewed.

- **PR #55 still needs the core release**, and the three findings above stand.
- **The CRM has nothing to switch to `beamlab_countries`.** It writes no amounts, prices or grouped numbers, and its dates are ISO (`YYYY-MM-DD`). It gets the library through core; a direct dependency would have no caller.

| Setup | Result |
|---|---|
| PR #55 on core `main` with beamlab_countries 2.2.1 | compile with warnings as errors, format, credo, `hex.audit`, dialyzer pass; 1184 tests, 0 failures (15 excluded) |
| `main` (`7fc97fc`) on core 3.15.0 with beamlab_countries 2.2.1 | compile with warnings as errors passes; 1183 tests, 0 failures (15 excluded) |

## Merged without waiting for core (2027-01-01)

Merged into `main` with one change in the commit after the merge: the attribute
is spread, `{%{style: "long"}}`, where the PR wrote `style="long"`. HEEx does not
check a spread attribute against the component's declaration, so core 3.15.0
compiles it without a warning and ignores it ("5m ago"), and a newer core writes
"5 minutes ago". A host gets the long text by updating core alone.

- **BUG - HIGH (the gate fails on 3.15.0): fixed** by the spread.
- **IMPROVEMENT - HIGH (raise the floor): no longer needed.** Both cores work.
- **IMPROVEMENT - MEDIUM (`:needs_unreleased_core`): open until the floor moves past 3.15.0.** The test of the long text fails on 3.15.0, so the tag stays. Then remove the tag and its `test_helper.exs` block, and write the attribute plainly again so that the compiler checks it.

Validated with this change: `mix precommit` passes on core 3.15.0; 1183 tests, 0 failures there (16 excluded: `:requires_catalogue` and the test of the long text), and 1184, 0 failures (15 excluded) on core `main` (`5716b03`) with the tag included.
