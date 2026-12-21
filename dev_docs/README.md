# dev_docs

Notes for people and agents working on this repository: reviews, plans,
handoffs, investigations. Nothing here is published. The Hex package is
`lib priv .formatter.exs mix.exs README.md CHANGELOG.md LICENSE`
(`package/0` in `mix.exs`); a document a host application needs goes into
`README.md` or a moduledoc. The layout follows core's (`phoenix_kit/dev_docs/README.md`).

## Where a document goes

| Folder | What | Name |
|--------|------|------|
| `pull_requests/` | One folder per pull request, and nothing else. The only folder with a year level. | `{year}/{pr_number}-{slug}/{AGENT}_REVIEW.md` |
| `release_reviews/` | A review of everything since the last release, made before the next one. | `{version}/{AGENT}_REVIEW.md` |
| `reviews/` | Every other review: direct commits, a batch of merges, a topic, a week. | `{YYYY-MM-DD}-{topic}/{AGENT}_REVIEW.md` |
| `handoffs/` | A note written for whoever picks the work up next: a session handoff, a brief sent to core or another module, a bug report or spec received from one. | `{YYYY-MM-DD}-{topic}.md` |
| `plans/` | The design of a change, written before or during it, and the research or assessment behind it. | `{YYYY-MM-DD}-{topic}.md` |
| `investigations/` | The diagnosis of one bug or failure mode. | `{YYYY-MM-DD}-{topic}.md` |
| `audits/` | A pattern checked across the whole codebase at one date. | `{YYYY-MM-DD}-{topic}-audit.md` |

Make a folder when its first document is written. Everything goes into a
folder; only this README stays directly in `dev_docs/`. Names are hyphenated,
never underscored.

## Reviews

- **Each agent writes its own file** (`CLAUDE_REVIEW.md`, `CODEX_REVIEW.md`,
  `GROK_REVIEW.md`, …) and never edits another agent's. Agents reviewing the
  same thing share the folder. `FOLLOW_UP.md` in that folder records how each
  finding was resolved, and is shared.
- **A PR review** goes in the PR's folder, one folder per PR number, the slug
  taken from the PR's title. When the same agent reviews the same PR again,
  the later file carries the date: `CLAUDE_REVIEW_2026-07-31.md`.
- **A release review** is filed under the version it is for:
  `release_reviews/0.23.0/`, the same dated-file rule for a second pass.
- **A review with no release and no single PR** is filed by the day of the
  review: `reviews/2026-10-23-prelive/`.
- **A review of several PRs at once** writes one file per PR under
  `pull_requests/`, and its summary under `reviews/`.
- Severities: `BUG - CRITICAL/HIGH/MEDIUM`, `IMPROVEMENT - HIGH/MEDIUM`,
  `NITPICK`. A review that fixed things names the commits.

## Moving a document

`git mv` it, then fix the links to it: `git grep` the old path in other
documents, `CHANGELOG.md`, `AGENTS.md`, and comments in `lib/` and `test/`.
