# Follow-up: PR #53

Closed on 2026-12-31 and folded into #54, which was merged with the core floor
at 3.15.0, the first release that has `ModuleChain`.

| Finding | Resolution |
|---|---|
| BUG - HIGH: the module needs a core that is not released | Fixed: the floor is 3.15.0 in `mix.exs`, `mix.lock`, the pin test, `AGENTS.md`, `README.md` and `managed_mirror.ex`, in the commit before the merge |
| IMPROVEMENT - MEDIUM: `:needs_unreleased_core` protects nothing | Fixed: tags and `test_helper.exs` block removed |
| NITPICK: the rollback here drops nothing | Fixed: the test comment says what a wrong 0 does here |
| NITPICK: `AGENTS.md` does not mention `ModuleChain` | Fixed, under "Database & migrations" |
