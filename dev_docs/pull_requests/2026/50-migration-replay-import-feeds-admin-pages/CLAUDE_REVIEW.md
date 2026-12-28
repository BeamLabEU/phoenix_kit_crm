# Claude review: PR #50 "Fix the V04 migration replay, schema-prefix reads, CSV import, interaction feeds and the CRM admin pages" (2026-12-28)

**Open** at the time of review (author mdon, head `8aa95f9`, six commits, based
on `5c1c83b`, three dependency commits behind `main`). It merges cleanly.
Reviewed on a trial merge into `main` (`be71b13`, core 3.14.1). The fixes below
are a separate commit on top of that merge.

## Findings

- **BUG - MEDIUM: the 100-row cap hides overdue plans (fixed).** The contact and company feeds used to be unbounded; now they read the newest 101 rows and split plans from records afterwards. Rows sort by `occurred_at`, so a plan past its time sinks as newer interactions are logged, and past 100 it leaves the Planned card: the "needs an outcome" row vanishes, though nothing but a person may close it. The project feed already had this. Records are now read with the cap and plans apart, without one (`:statuses` on `list_involving/2` and `list_for_company/2`, which `list_for_project/2` already had).
- **BUG - MEDIUM: an edit can open as an empty composer, and Save then writes a second interaction (fixed).** Edit is checked against the feed instance, but the drawer's composer is a new instance that reads the capped feed again. If a newer row has pushed the edited one out by then, `load_for_edit/2` found nothing and left a blank "Log an interaction" form. The PR's `editing_row` copy covers only what happens after the edit has opened. The PR's own test for this ("an edit still saves after newer rows push its interaction out of the feed") hits the same race and is flaky: it passed in one full run and failed repeatedly when run alone. The row is now read by itself when it is not in the feed, `owns_row?/2` still decides, and the saved parties come from the row, not from the feed.
- **BUG - MEDIUM: trashing a contact does not refresh the feeds that now hide its rows (fixed).** `list_involving/2` newly hides a row anchored on another, trashed contact. The company rule it copies has `notify_company_visibility/1` to tell open party feeds; the contact side told only project feeds, so an open page went stale on trash and on restore. Added `Interactions.notify_contact_visibility/1`.
- **NITPICK: the README intro still said "Roles opt in to CRM access"**, which the PR corrects everywhere else (fixed).
- **NITPICK: `Lists.broadcast_members_imported/2` queries outside a rescue.** It runs after the rows have committed; a database error in that one count read would fail the chunk in the UI. Not fixed: the next chunk's queries would fail the same way.
- **NITPICK: "delete only from the trash" is a check on a read, not in the DELETE.** A restore between `get_contact/1` and `delete_contact/1` still loses. The window is milliseconds and the reported case (a stale page) is closed. Not fixed.
- **NITPICK: `Contact.display_name/1` now answers a translated "Untitled", and a party snapshot stores it** in the author's language. Only for a contact with neither name nor email, and a name is required. Not fixed. `StaffLink` still says "Unnamed".
- **NITPICK (before this PR): Edit on a row deleted before the drawer opens still gives an empty composer.** Not fixed here.

## Checked, clean

- **V04 replay guard:** looks for the types table in the chain's own prefix and returns before the DELETE and the rename; a pre-V10 database still normalises.
- **`SiblingTable`:** the prefix goes on the schemaless queries only; `to_regclass($1)` gets a quoted schema. `catalogue_import.ex` already used its own prefix.
- **List overlap by email:** trashed contacts are left out before the count, distinct lists are counted, a membership with no email keys on its contact.
- **CSV separator:** read off the header, a tie stays a comma, so a single-column `email` file still parses. The row numbering is unchanged.
- **List slug:** a stored slug survives a rename; a cleared one is derived again.
- **Contact form:** the panel's create / link / resolve / unlink keep the login box in step, and a linked contact no longer re-runs find-or-create on Save.
- **`:members_imported`** is handled by both list pages.

## Validation

Trial merge as the PR stands: 1148 tests, 0 failures. With the fixes: 1151
tests, 0 failures (four partitions). The three new tests fail on the PR's own
code. `mix precommit` passes.

## Verdict

Mergeable with the fixes. The PR's description matches the code.
