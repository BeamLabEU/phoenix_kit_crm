# Claude review — PR #47 "Add a Content-Security-Policy lint test and document nonce-policy support" (2026-12-11)

Merged as `659fcba` (author timujinne; the merge carries Codex's fixes, see
`CODEX_REVIEW.md`). Read: `test/csp_inline_tags_test.exs` as it stands on
`main`, the AGENTS.md section, `js_sources/0`, the bundle
(`priv/static/assets/phoenix_kit_crm.js`), core's
`guides/content-security-policy.md` and `PhoenixKitWeb.CSP` in the locked core
(3.11.0). Reviewed after the fact, so against today's tree, not the merge's.

## Findings

- **IMPROVEMENT - MEDIUM: the lint and the AGENTS.md section describe a core floor that no longer exists.** Both were written when the requirement was `>= 3.5.0`: `PhoenixKitWeb.CSP` (core 3.10.0) was "newer than the core floor", so an inline tag had to read its nonce through a feature-detecting `PhoenixKitCRM.Web.CSP` wrapper, the lint accepted only `nonce={PhoenixKitCRM.Web.CSP.nonce(:kind)}`, and a second test failed any direct `PhoenixKitWeb.CSP.…(` call in `lib/`. `387cc94` raised the floor to `>= 3.11.0` (the pin test rejects 3.10.x), which made every one of those statements false: the first person to add an inline tag would be told by the doc to copy a wrapper from `phoenix_kit_hello_world` for a core nobody can install with this module, and the lint would refuse the plain, correct `nonce={PhoenixKitWeb.CSP.nonce(:style)}`. **Fixed:** the lint accepts exactly core's call for the tag's own kind; the "helper only" test is replaced by one asserting `PhoenixKitWeb.CSP.nonce/1` exists; the exemption test gains the wrong-kind `<script>` case and two "a nonce from somewhere else is not the page's" cases (`nonce="abc"`, `nonce={@nonce}`); the moduledoc, the failure message and AGENTS.md say what is true now ("on a core with nonce support" hedges dropped).
- **NITPICK: three shapes the handler patterns do not see** (probed, not fixed — each is fail-open only for markup nobody here writes, and tightening them buys false positives):
  - an attribute at column 0 (`onclick="…"` with no leading whitespace): the pattern wants `\s` before `on`. HEEx in a `~H` is always indented.
  - a handler given as data, `<div {[onclick: "x()"]}>` or through `@rest`: no `=` to match.
  - in the bundle, `el.setAttribute("onclick", …)` — blocked by a nonce policy exactly like an inline attribute, and not matched (the bundle pattern wants `on…=` followed by a quote). The bundle has one hook and no `setAttribute`.
- **NITPICK: the handler pattern is fail-closed on component attributes that start with `on`** (`<.x once={…}>` is reported; only `only=` is exempted). Nothing in `lib/` trips it today; whoever adds one extends the lookahead.

## Checked, clean

- **Inline `style="…"` attributes are rightly out of scope.** Core's guide tells the host to send `style-src-attr 'unsafe-inline'` (the kit sets style attributes itself), so the lint has nothing to enforce there; `lib/` has none anyway.
- **The exemption logic** (after the Codex fix) reads attributes, not substrings: `data-src`, a `src=` inside another attribute's value, `<style src>` and a nonce of the other kind are all refused — confirmed by running the cases.
- **The tag scanner is fail-closed.** A `<script>` in a plain Elixir string or a `raw/1` call is reported like one in a template; doc heredocs, HEEx comments and `#` lines are blanked with line numbers kept.
- **The bundle inventory** compares `{lib,priv}/**/*.{js,mjs,cjs,jsx,ts,mts,cts,tsx}` against `js_sources/0`, so a second shipped file cannot go unscanned.
- **The nested LiveView claim** holds on the locked core: `use PhoenixKitWeb, :live_view` carries `on_mount PhoenixKitWeb.CSP`, and `ProjectClientLive` uses it (pinned by a test).
- **The bundle** builds its warning lines with `innerHTML` from `esc/1`-escaped text only; no `eval`, no `new Function`, no created `<script>` / `<style>`.

## Gate

`mix precommit` clean (format, `compile --warnings-as-errors`, credo `--strict`, dialyzer with the repository's ignore list, `hex.audit`). `mix test`: 1098 tests, 0 failures, 15 excluded (`:requires_catalogue`).
