# Design decisions (2026-12-26)

Leftovers from the review rounds of PR #50, settled with the external AI panel.
Panel: codex (GPT-6.3-Astra), grok (Grok 4.7), agy (Gemini 4 Neon, told to use no tools), vibe (Mistral Large 4), kimi (K3.1 Pro). Each seat gave a verdict per item on a brief with file:line context; decisions below follow the arguments, not the vote count. Items marked **Max** are not built: they are data-model, hard-to-undo, money/pricing or visible privacy/security calls.

| # | Question | Decision | Why |
|---|---|---|---|
| CR1 | List overlap always empty | Overlap computed on subscribed members' snapshot email (citext, non-blank), distinct lists counted, trashed contacts excluded (a membership with no email keys on its contact); hint and empty state reworded. Built: f13b6c7 | Matches how lists are filled (every add creates a contact). |
| CR2 | Per-row broadcasts during an import | Imports pass `broadcast: false` per row; one list-level refresh event per committed chunk (CSV and plain-text paths, `run_chunk/4`), event `:members_imported` `%{list_uuid, subscriber_count, added}`; manual adds unchanged. Built: bf89afa | Fixes the cause and moves the import's broadcast after commit. |
| CR3 | Unbounded contact/company feeds | All three feeds fetch 101, show 100 and a "showing the newest 100" note; the composer loads the row it edits from the DB (scoped) instead of the loaded list. Built: bd85d79 (the composer keeps a copy of the row it edits rather than re-reading; the open edit was already built on a fresh read) | Codex: editing an interaction outside the newest 100 would otherwise be refused. Paging can follow. |
| CR4 | Delete confirm omits interactions | Confirm says the contact/company and the interactions logged on it, with their files, are deleted (et/ru). Built: fb318d5, fb11391 | Generic and accurate; no count queries. |
