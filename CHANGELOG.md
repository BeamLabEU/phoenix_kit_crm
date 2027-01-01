# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## 0.25.0 - 2027-01-01

No migration.

### Added

- **Show older on the interactions feed** (#51). The feed showed the newest 100 interactions with no way to reach the rest; each press brings in 100 more, and a refresh keeps them.
- **Ukrainian translation** (#52).

### Changed

- **Requires `phoenix_kit >= 3.15.0 and < 4.0.0`** (was `>= 3.14.1`). Update core together with this release (`mix deps.update phoenix_kit`); a host on an older core stays on the previous version.
- The events panel, the list members, the import report and the organizations table use core's pagers, times, stat tiles and empty state (#54). Event times show in the viewer's time zone on hover and keep themselves current, and the events pager always offers the first and last page.
- Event times read in words ("5 minutes ago") on a core newer than 3.15.0; on 3.15.0 they stay short ("5m ago") (#55).

### Fixed

- **`mix phoenix_kit.update` no longer takes an unreadable database for a missing installation.** The migration version is read through core's `ModuleChain`, which raises when it cannot read it. A failed read used to count as "not installed", which could produce a migration whose rollback drops the module's tables. (#54)
- The Lists page's Active tab has its own label in Estonian and Russian; it used the word for a single record's status.
- The company picker says that the company is picked, not the role.

## 0.24.0 - 2026-12-28

### Changed

- **Core pin raised to `>= 3.14.1 and < 4.0.0`.** The release is verified
  against core 3.14.1, which is also what `mix.lock` resolves. Hosts on core
  3.13 or 3.14.0 need to upgrade core first.
- **Interaction feeds show the newest 100 records** on the contact and company
  pages, as the project's Client tab already did, and all three say so when
  older ones exist. Plans are never cut: an overdue one stays under Planned
  until someone says what became of it.
  `Interactions.list_involving/2` and `list_for_company/2` take `:statuses`,
  and `list_involving/2` takes `:limit`.
- **List overlap compares email addresses**, not contact records. Adding a
  person to two lists makes two contacts, so the report used to stay empty.
- **An import sends one list event per committed chunk** (`:members_imported`
  on the `crm:lists` topic) instead of a `:member_added` per row. A subscriber
  that counted on the per-row event during imports needs to handle the new one.
- **Permanent delete works only on a trashed contact or company**, and its
  confirmation names the interactions and files that go with the record.
- The Role Access texts say what the switch does: it gives a role a CRM page
  listing its holders and grants no access.

### Fixed

- **Updating a host no longer touches a custom party role with the key
  `client`.** The migration chain replays every version, and V04's old cleanup
  renamed or deleted the holders of that role on databases already at V10.
- Installs with a schema prefix read the staff and projects tables from that
  prefix, so staff attendees' calendars and notifications and the Client column
  on the projects list work there.
- CSV import reads semicolon- and tab-separated files, says when the header has
  no `email` column, and reports a row that failed for another reason (an
  over-long name) as "Could not be saved" instead of "Invalid email".
- Renaming a list keeps its slug. On the new-list form the generated slug
  follows the name while it is typed; it used to stop at the first letters.
  Names in other scripts are romanized.
- The contact form keeps a linked account when the contact's email is edited or
  cleared, keeps the membership of a trashed company, and says so when login is
  refused because the email belongs to an account the CRM may not link.
- A trashed contact or company cannot be opened for editing, where a save
  could bring it back without a restore.
- Editing an interaction works when newer ones have pushed it out of the feed,
  and one deleted meanwhile is reported instead of failing without a reason.
- Interactions logged on another contact are hidden while that contact is in
  the trash, and open pages refresh when it is trashed or restored.
- The projects API answers 409 `no_client` when the project's client company is
  in the trash, instead of creating an interaction nobody could read.
- Accented letters stay in a derived party-role key (`edasimuuja`, not
  `edasimu_u_ja`).
- Switching the module on registers the role pages' subtabs without a restart.
- A nameless contact or company reads "Untitled" in the viewer's language, the
  word core's edit pages use.
- The list members table tells an empty search or filter from an empty list,
  and a huge page number no longer crashes it.

## 0.23.0 - 2026-12-21

### Changed

- **Core pin raised to `>= 3.13.0 and < 4.0.0`.** The release is verified
  against core 3.13.0, which is also what `mix.lock` resolves. Hosts on core
  3.11 or 3.12 need to upgrade core first.
- **Edit pages are named by their record.** The company, contact and list edit
  pages show the record's name in the header bar, linked to its own page, and
  the browser tab reads "Edit <name>"; the breadcrumb trail stops at the list.
  The party-role edit page names the role in the header without a link (a role
  has no page of its own). The titles come from core's
  `PhoenixKitWeb.PageHeading`, so the wording and its translations match core's
  own edit pages. The fallback kept for cores without `page_heading` (the record
  as the last crumb, titled "Edit") is gone with the raised floor.

## 0.22.0 - 2026-12-06

### Added

- **The CRM settings are listed and found on core's Settings overview.** The
  settings tab describes itself in its `metadata`, so `/admin/settings` shows
  the CRM section with a sentence and links to its General, Role Access and
  Party roles tabs, and its search finds them in the page's language or by
  words such as "supplier" or "permissions". Translated in English, Estonian
  and Russian.

### Changed

- **Core pin raised to `>= 3.11.0 and < 4.0.0`.** The release is verified
  against core 3.11.0, which brings the Settings overview. Locked core is
  3.11.0.

### Fixed

- The projects API counts string lengths in code points, as the `varchar`
  columns and the 0.21.0 changesets do. A subject, location or party name with
  decomposed accents could pass the API's check and then be refused by the
  changeset, without the field's own "at most N characters" message.
- The managed-organization manager search button was untranslated in Estonian
  and Russian.

## 0.21.0 - 2026-11-29

### Added

- **External references on companies and contacts (V11).** `external_source`
  names an outside system and `external_id` is its id there, so an importer or
  sync finds the record it wrote last time. A pair is unique per table, trashed
  rows included, and an id needs its source. The source is stored trimmed and
  lowercase. Look records up with `Companies.get_company_by_external_ref/2`,
  `Contacts.get_contact_by_external_ref/2` and the batched
  `map_companies_by_external_ids/2` / `map_contacts_by_external_ids/2`. Both
  forms edit the fields, the profile pages show them, and the projects API's
  `/ext/companies` answers them. Translated in English, Estonian and Russian.
- **The supplier backfill carries catalogue V8's primary contacts.** With the
  catalogue's `phoenix_kit_cat_supplier_contacts` table present,
  `mix phoenix_kit_crm.import_suppliers_from_catalogue` matches on the primary
  email and web address ahead of the free text, fills the company's empty
  email, phone and website (never overwriting a value), and adds the primary
  person as a contact at the company. Without the table the run is unchanged.
- A Content-Security-Policy lint test: the module's templates and hooks bundle
  carry no inline `<script>` / `<style>`, no inline event handler and no string
  evaluation, so the pages work under a nonce-only host policy.

### Changed

- `--apply` in the catalogue backfills commits each supplier or manufacturer as
  one transaction: the source row is locked and its link re-checked, so a
  failed stamp leaves no orphaned company, role or contact, and two runs cannot
  create the same company twice.
- Dependencies updated; locked core is 3.10.0.

### Fixed

- Length checks count code points, as the `varchar` columns do. A value with
  decomposed accents could pass validation and then fail on the write, crashing
  the form instead of showing a field error. This covers companies, contacts,
  memberships, lists, interactions and their parties.
- The docs build no longer warns on `expected_schema/0`.

## 0.20.0 - 2026-11-15

### Changed

- **Core pin raised to `>= 3.5.0 and < 4.0.0`**, the minimum core every module
  now requires. Cores 2.65 to 3.4 are no longer supported. The feature detection
  and fallbacks kept for them are gone, so the managed mirror option is always
  offered. Locked core is 3.6.0.
- **Public pages no longer download the CRM's JavaScript on core 3.6.0.**
  `js_sources/0` marks the hooks bundle `scope: :admin`, so that core serves it
  with the admin bundle, fetched when the interaction composer first mounts.
  Core 3.5 ignores the keys and still loads the file with the public bundles.
- **Roles show their label, not their key.** Since core 3.5.0 a role's name is a
  fixed key and people see its translated label. The role subtabs show the label
  in the primary language; the Role Access list and the role page show it in the
  viewer's language.

### Fixed

- The managed-mirror test follows core's rule since 2026-11-09: an account added
  to a session stack stands on its own authority.

## 0.19.0 - 2026-11-05

### Added

- Explicit **Create managed organization** on a company's mirror panel, requiring
  an own-account administrator and an active first manager. It uses core's
  authorized creation lifecycle, preserves shared contact emails and never
  grants access or falls back automatically when an email is already taken.
  The option needs core 3.3.0 and stays hidden on older supported versions.
- Managed mirror email mapping uses `contact_email` in creation, comparisons,
  resolution and reverse adoption. Account panels, pickers and organization
  lists show contact addresses; claimed account profiles stay read-only from
  the CRM. New copy is translated in English, Estonian and Russian.

### Changed

- Update locked core to 3.3.0, so the managed mirror tests run instead of
  skipping. The `>= 2.65.0 and < 4.0.0` pin is unchanged.

### Fixed

- Update locked Bandit to 1.14.1 for the HTTP/2 memory-amplification advisory
  (EEF-CVE-2026-116078) that blocked dependency audit.
- The migration-owner wiring test clones the configured test database, so an
  isolated `PGDATABASE` run never relies on a stale default database.

## 0.18.0 - 2026-10-27

### Changed

- **Core pin widened to `>= 2.65.0 and < 4.0.0`:** works with core 3.x (core 3.0 stops creating the module tables; this module's own chain builds its tables). The floor is the first core with the `file_references/0` and `expected_schema/0` callbacks, which now carry `@impl PhoenixKit.Module`.

### Added

- **The module supplies the manifest of its 11 tables** (`expected_schema/0`, `PhoenixKitCRM.ExpectedSchema`), so `mix phoenix_kit.repair` and `mix phoenix_kit.doctor` check and repair them again, now from the module's own chain instead of core's manifest. Generated from `PhoenixKitCRM.Migrations` by core's `dev_docs/squash/generate_module_manifest.exs`, never edited by hand. Core uses it from the first release after 2.64.1; before that nothing reads it. Repair is additive (it creates what is missing and reports the rest) and checks the tables only while the database is at the chain's current version. No migration.

## 0.17.0 - 2026-10-24

**Upgrading:** run `mix phoenix_kit.update` (migrations V09 and V10). A host
that shows the contact **Orders** tab must add `config :phoenix_kit_crm,
orders_bridge: MyApp.CRMBridge` before upgrading, or the tab disappears (see
Changed).

### Added

- **Interactions can be plans** (migration V09: `status`, `planned_at` and
  `location` on interactions). `status` is `planned`, `happened` or
  `cancelled`; every existing row becomes `happened`. A plan is the
  interaction itself: "Log what happened" and "It was cancelled" change that
  row, `planned_at` keeps the agreed start once the real one is known, and a
  plan past its time waits as "needs an outcome". A plan logs no time on the
  project; its time reaches the ledger when it is saved as happened or
  cancelled, and a row with logged time cannot be made a plan again. One
  composer writes all three, and the contact and company pages now use the
  same feed, Planned card and drawer (`Web.InteractionsDrawer`), so planning
  works without a project. The small "Plan ahead" form and the project event
  behind it are gone. `list_recent/1` and `count_interactions/0` leave plans
  out; `list_planned/1` is the overview's new Planned list.
- **Notifications and history for plans.** The activity trail records planned,
  moved, cancelled and logged, and the users behind a plan's parties are told
  when they are added, when it moves, when it is cancelled and when it is
  reinstated (`InteractionNotifier`).
- **An end time on interactions** (`Interaction.ended_at/1`, read from start
  plus minutes, no new column). The composer has an **Ended** field and a "Set
  to now" button, and offers the people this page's interactions involved
  lately as one-click chips.
- **Interactions on calendars.** The projects hub's Calendar tab shows a
  project's interactions, and a person's own calendar shows the ones they
  wrote or are a party to (`CalendarItems`). Each calendar reads them on load,
  and both hooks are ignored when the projects or calendar module is absent.
- **The client as a column on the projects list** (`project_columns`).
- **A project sees the interactions other projects logged with its client.**
  The Client tab lists them read-only, with a badge naming the project; the #
  search offers them.
- **Admin-defined party roles** (migration V10: the
  `phoenix_kit_crm_party_role_types` table, seeded with supplier,
  manufacturer, customer and partner). The `party_roles.role` CHECK becomes a
  `RESTRICT` foreign key, so a role in use can only be archived, never deleted
  or re-keyed. A new **Settings → CRM → Party roles** tab lists, reorders,
  archives, restores and deletes roles, and edits translated names and
  descriptions, the badge and the icon. Built-ins can be renamed but not
  archived or deleted. `PartyRoleTypes` manages types from code (including
  `ensure/3` for hosts); `grant_role/4` accepts any active key.
- **Projects API:** `status`, `location`, `planned_at`, `overdue` and
  `ended_at` (accepted in place of `duration_minutes`; sent together they must
  agree) on interactions; `status` and `updated_since` filters on the list;
  `GET /ext/interactions/{id}`; `?of=client` for the client's interactions
  from other projects, where `PATCH` answers 403 `other_project`; and each row
  carries `project_uuid`. A row with logged time cannot be re-planned (422).

### Changed

- **The contact Orders tab reads its bridge from config**: `config
  :phoenix_kit_crm, orders_bridge: MyApp.CRMBridge`, a module exporting
  `orders_for_contact/1` that returns a list of maps with `:number`, `:path`
  and `:inserted_at`. Without the key the tab is hidden. Malformed rows are
  skipped with a warning. A bridge that raises, exits (a `GenServer.call`
  timeout, say) or returns something other than a list shows the empty state
  and no longer crashes the contact page.
- The Gettext backend is split by locale and domain (`split_module_by`).
- Locked dependencies refreshed (`phoenix_kit` 2.64.1, `bandit` 1.13.1 and
  `thousand_island` 1.6.0 for the `hex.audit` advisories).

### Fixed

- `GET /ext/interactions` applies its filters and ordering before the
  200-row limit, so many future plans no longer hide completed history, and
  the `now` polling cursor is taken before the read, so a write racing the
  request is no longer missed by the next `updated_since` poll.

## 0.16.0 - 2026-10-05

### Added

- **Meetings and calls logged on a project** (migration V08: `project_uuid`
  and `duration_minutes` on interactions, run `mix phoenix_kit.update`). The
  projects hub's Client tab lists the client company's interactions for the
  project and logs new ones in a drawer: type (a new "message" type), subject,
  body, when and time zone, duration, and the parties (contacts, staff people,
  free text, or the viewer as "me"). Each attendee's minutes go to the
  project's ledger as billable or non-billable time; editing a meeting loads
  the saved parties and the time already logged, and amends, removes or adds
  entries.
- **Planning.** "Plan a meeting" creates a project event; "Log what happened"
  opens the composer with the plan picked, and the record links back to it.
- **The projects JSON API**: `/ext/interactions` (list with `since` and
  `limit`, get, create, update; `parties`, `event_uuid`, `tasks`) and
  `/ext/companies` (the project's client with the people at it), on the
  `interactions:read` / `interactions:write` scopes. The Client extension now
  declares a `log_interaction` action.
- **Interactions are mentionable** (`crm_interaction`): a task whose
  description carries the `#` chip is listed on the meeting, and the meeting
  lists its tasks; "Add task" on a row opens the new-task page with the chip
  filled in. Contacts and companies resolve through the same
  `resource_links/0`.
- A project's feed follows changes live, including rows anchored to a contact
  or a former client, anchor trash and restore, and meetings moved or planned
  on the hub's calendar.

### Fixed

- A viewer without write access to the Client tab could delete, log and plan
  meetings by sending the events directly; the component and the tab now
  refuse them, and Edit checks the row's anchor the way Delete does.
- A staff attendee's time was logged again on every edit of a meeting.
- A failed ledger write is no longer hidden by the closing drawer, a partial
  failure keeps its retry state, and a failed ledger read cannot duplicate
  time already logged.
- Changing only Billable on an edit now updates the existing entries.
- Interactions of a trashed contact or company no longer list on a project.
- The projects API answers 422 instead of failing on non-string party names,
  non-uuid references, a malformed `event_uuid`, blank names and NUL bytes,
  and checks `tasks` before writing anything.

## 0.15.1 - 2026-09-28

### Changed

- The comparison screen's moduledoc is English only, and no longer calls the
  read-only report a reconciliation.
- Locked dependencies refreshed (`phoenix_kit` 2.41.2, `phoenix_kit_comments`
  0.4.9, `hackney`, `mint`).

## 0.15.0 - 2026-09-25

### Changed

- **Requires `phoenix_kit` 2.38.0 or later** (`>= 2.38.0 and < 3.0.0`). CRM
  now runs on core's shared toolkits instead of its own copies: contact,
  company and interaction media on `Storage.ResourceFolders` (a folder trashed
  in `/admin/media` is never uploaded into again); the media reorganizer on
  core's `ResourceSource`; file icons and sizes on `Utils.Format`; the actor on
  `PhoenixKitWeb.Actor`; activity on `PhoenixKit.Activity.log/3`.
- Each admin's column choices on the role pages and the Organizations page are
  kept in core's per-user view preferences (`crm.organizations`,
  `crm.role.<uuid>`) and picked in core's live column modal, which saves every
  change at once. Migration **V7** copies each saved, non-empty choice from
  `phoenix_kit_crm_user_role_view` once; that table is kept but no longer read.
- The admin header trail: the module is the section and the page title is the
  page, instead of dash-joined "CRM — …" titles.

### Removed

- `PhoenixKitCRM.UserRoleView`, `PhoenixKitCRM.UserRoleViewConfig` and
  `PhoenixKitCRM.Web.ColumnModal`, replaced by core's view preferences and
  column modal. `ColumnConfig.get_columns/2` and `update_columns/3` remain.

### Fixed

- Trashing or restoring a contact or company is one row-reading `UPDATE`: it
  no longer erases a metadata key another session wrote since (the avatar),
  and two sessions trashing the same record get one success and one
  `:already_trashed`. It still bumps `updated_at`.
- The contact and company forms can no longer set or clear the server-owned
  `avatar_uuid` / `trashed_from_status` metadata keys.
- Removing an image clears the avatar only while it is still that image; the
  avatar write can no longer race a detach or land on a record trashed since.
- Interaction uploads keep their file names and document types and surface
  failures; LiveView form recovery works on the CRM edit forms and composer.

## 0.14.2 - 2026-09-20

### Changed

- Unset and empty copy now says what is true: the contact form's company
  select reads **— Company not set —** instead of "— none —"; a company with
  no members reads "This company has no contacts yet."; a project with no
  client reads "Client not set." `et` and `ru` translations updated to match.

## 0.14.1 - 2026-09-19

### Changed

- The Catalogues module is named by its own name everywhere CRM refers to it:
  the company profile's tab is now **Catalogues** (its `?tab=catalogue` id is
  unchanged), the "items could not be displayed" notice reads "The Catalogues
  module may be unavailable", and the backfill tasks' missing-table guard says
  "Catalogues module not installed". `et` and `ru` translations updated to
  match.

## 0.14.0 - 2026-09-16

### Added

- `PhoenixKitCRM.MediaReorganizer`, registered through `media_reorganizer/0`
  for core's media reorganizer (core 2.24.0+). Its plan moves each contact's,
  company's and interaction's legacy `crm-*-<uuid>` folder under the parent the
  `:attachments_parent_folder` hook returns. It reports ambiguous duplicates,
  copies moved elsewhere, hook failures, and orphaned folders (record missing
  or trashed, or an interaction whose contact/company is trashed). Without the
  hook configured, the plan only reports and moves nothing.

### Fixed

- A contact or company with no `name` is labeled by its uuid in the plan, so
  its folder is planned normally instead of the action being rejected as
  invalid.

## 0.13.0 - 2026-09-15

### Added

- Attachment folders can be created under a host-configured parent
  (`config :phoenix_kit_crm, :attachments_parent_folder, {mod, fun}`, called as
  `fun(kind, actor_uuid, record_uuid)` or `fun(kind, actor_uuid)`). The parent
  decides where a new folder goes; existing folders are found by name wherever
  they live — under the parent, at the root, or moved elsewhere — so turning the
  setting on, re-pointing it, or moving a folder in `/admin/media` never strands
  media or creates a twin.

### Fixed

- A record's `Images` subfolder is resolved only inside its own folder. A
  host's own top-level `Images` folder could otherwise be picked up as the
  record's Images folder, sending uploads there and letting Remove trash the
  host's files.
- HexDocs source links point at the `v`-prefixed release tag.

## 0.12.0 - 2026-09-07

### Added

- Tabs on the CRM settings page — General / Role Access — matching the
  tabbed treatment core applies to its own Settings pages.

### Fixed

- CRM settings page's breadcrumb was missing entirely (no `page_section`
  assign), so it showed bare "CRM settings" instead of "Settings / CRM".
  Page title also shortened from "CRM settings" to "CRM" to match the
  sidebar.

## 0.11.0 - 2026-09-06

### Fixed

- **Interaction times are the viewer's time again** (#33). The viewer's
  timezone was turned into an integer number of hours with `Integer.parse/1`.
  Since core moved the setting to IANA identifiers, `Integer.parse("Europe/Tallinn")`
  is `:error` → `0`, so on every account that had touched the timezone picker
  the timeline rendered UTC, the composer's "When" prefill was UTC, and a
  hand-typed local time was stored hours off. `InteractionHelpers.tz_offset/1`
  is replaced by `viewer_tz/1`, which returns the stored value itself — an
  IANA id or a legacy fixed offset, never a number — and every conversion now
  goes through core's per-instant helpers (`shift_to_offset/2`,
  `parse_datetime_local/2`, `format_datetime_local/2`), so a named zone
  follows daylight saving on the date typed rather than on today's offset. The
  assign is `tz` throughout: `CRMLive`, both show LiveViews,
  `InteractionsComponent`, `EventsComponent`.
- **Half-hour zones no longer warn on a correct machine** (#33). The composer's
  "this device is somewhere else" check compared whole hours, so every account
  on UTC+5:30 (Mumbai, Delhi, Kolkata, Colombo) or UTC+9:30 (Adelaide, Darwin)
  saw the warning permanently. It compares minutes now.
- **An unreadable "When" is a save error, not a silent "now"** (#33). A browser
  without a real `datetime-local` widget posts free text; the schema's default
  would have stamped the save with the current time behind the user's back.
- **The `CrmWhenWarnings` hook resolves the field's own date** (#33). It
  re-derives the instant from the browser's timezone database at the date in
  the field, resolving a repeated or skipped wall clock the way the server
  does — the first occurrence for a fall-back hour, the jump instant for a
  spring-forward gap — instead of adding one fixed offset to everything.
- **The CRM Overview no longer reads the site timezone twice per page load**
  (#33 review). `CRMLive` resolved the viewer's zone in `mount/3`, which runs
  twice, and the site fallback is an uncached settings query; it now resolves
  in the connected branch of `handle_params/3`, like both show LiveViews.

### Added

- **Schema V6 — `phoenix_kit_crm_interactions.time_zone`** (#33). The zone an
  interaction's wall clock was typed in (an IANA id or a legacy offset,
  `varchar(64)`, nullable), stamped by the composer on save — including the
  blank-When path that lets the schema default `occurred_at` to now. When the
  timezone value moved to IANA ids and the composer turned out to read it as
  `0`, the affected rows could not be repaired, because nothing recorded which
  zone each one was entered in. Rows written before this column are `nil`.

## 0.10.0 - 2026-09-02

### Added

- **Company-anchored interactions — schema V05** (#32). An interaction now
  anchors to exactly one record: `contact_uuid` XOR `company_uuid`, both hard
  FKs, pinned by a DB CHECK (`num_nonnulls(...) = 1`) added `NOT VALID` and
  validated separately. "Anchor" is the deliberate word — `subject` is the
  title column. The anchor is immutable after create:
  `Interaction.changeset/2` is now create-only (the only changeset that casts
  anchor fields) and `Interaction.update_changeset/2` is its edit twin, so an
  edit can never move a row between feeds, activity ownership and broadcasts.
  No data migration — every existing row has a contact and no company.
- **A dual-anchor interactions component** (#32). `InteractionsComponent`
  serves the contact page and the company page from one module;
  `CompanyInteractionsComponent` (a read-only member rollup) is removed. In
  company mode it composes company-anchored interactions and merges the
  members' own behind an `All | Company | People` filter, with
  `Interactions.list_for_company/2` combining both arms in one query so
  ordering and `:limit` apply to the merged window.
- **`crm:company:<uuid>:interactions`** (#32) — a company interaction-feed
  PubSub topic, the symmetric twin of the contact one, deliberately separate
  from `topic_company/1` (which signals record/roster changes and triggers
  heavier reloads than a feed refresh needs).
- **Search-independent counts on every index tab** (#32).
  `Contacts.status_counts/0`, `Companies.status_counts/0` and
  `PartyRoles.role_counts/1` each answer in one grouped query, zeros included.
- **`Companies.list_companies/1` `:without_contacts`** (#32) — companies with
  no membership to a live contact, using the roster's own visibility rule, so
  a company listed there really does have an empty Members tab.
- **`Interactions.list_recent/1`** (#32) — the newest interactions across the
  CRM with the anchor preloaded, excluding rows whose anchor is trashed.
- **Role-access changes are logged** (#32). `RoleSettings.set_enabled/3` takes
  `:actor_uuid` and writes `crm.role_access_enabled` / `crm.role_access_disabled`
  — this grants or revokes CRM access for everyone holding the role and was the
  module's only unlogged mutation.

### Changed

- **The overview is a front door, not a count strip** (#32). Companies and
  contacts hero cards, a by-role band whose counts deep-link the pre-filtered
  index, a conditional needs-attention row (companies with no live contacts →
  `?filter=no-contacts`), the newest interactions, and a demoted Lists row.
  Portal access moved to the CRM settings page, where each enabled role now
  shows its user count and a link into its portal view.
- **Honest filter strips on both index pages** (#32). The default tab is now
  **All** — everything not trashed, exactly the scope it always was but no
  longer mislabelled "Active". The Active/Inactive pair appears only once
  inactive records exist, role and status tabs render only with results (or
  while active), every label carries its count, the toolbar count names what
  the filter shows, and a tab click resets search.
- **The company page starts at its tabs** (#32). The in-body header band is
  gone — the name lives in the layout header, Edit rides the layout's
  `page_action` chip, and the identity block (logo, status, role badges) opens
  the Overview tab.
- **The project Client tab** reads `list_for_company/2` (#32), so "recent
  interactions with this client" now includes the company's own, not only its
  members'.
- `tz_offset/1`, `format_local/2`, `current_user_uuid/1` and
  `current_user_name/1` are single definitions in `InteractionHelpers` (#32) —
  they were verbatim copies across the show LiveViews and the overview, so an
  interaction now shows the same time on every page that renders one.

### Fixed

- **A hard-deleted parent's interactions vanished without cleanup** (#32). The
  FK CASCADE bypasses `delete_interaction/2`, the only path that purges an
  interaction's media folder and broadcasts its deletion. Both delete contexts
  now collect the doomed rows inside their transaction and hand them to
  `Interactions.cleanup_cascaded/1` after the commit.
- **Trashing a company left open contact feeds stale** (#32). A trashed
  company's anchored rows are hidden from every involving feed;
  `notify_company_visibility/1` now tells each affected party contact's page so
  it stops showing them without a reload. Restore does the mirror.
- **One unknown extension cost every attachment its upload** (#32).
  `allow_upload` refuses any `:accept` extension the mime library cannot name,
  and the raise landed in a silent rescue that disabled the dropzone entirely
  (`.m4a` / `.ogg` / `.mkv` are unknown to mime 2.0.7). The accept list is
  filtered through `MIME.has_type?/1`, the rescue now logs, and a rejected
  upload entry shows why instead of sitting at a frozen progress bar.
- **A dropped attachment left no trace** (#32). `attach_files/3` swallowed a
  missing-folder failure after the interaction had already saved and the
  composer had cleared its staged list; it now logs what was lost.
- **Deleting an interaction from a page that does not anchor it** (#32). The
  feed's Delete had one gate (the row is in this feed); it now has two — the
  row must also be anchored here, so a row that merely spills in via party
  involvement or the member rollup is read-only and managed from its own page.
  A concurrent delete's `Ecto.StaleEntryError` refreshes instead of crashing
  the LiveView into a reconnect.
- **Role-checkbox alignment** on the contact and company forms (#32) — daisyUI's
  `label` + `fieldset-legend` classes carry their own block spacing and sat the
  text visibly off the checkbox.
- The migration prefix guard used `~r/^...$/`, which PCRE also matches before a
  trailing newline; it is now anchored with `\A` / `\z` (#32).

## 0.9.0 - 2026-08-31

### Added

- **Manufacturers backfill** (#31). `mix
  phoenix_kit_crm.import_manufacturers_from_catalogue` — the twin the supplier
  import shipped without. Dry-run by default, `--apply` writes; idempotent via
  V178's `crm_company_uuid` stamp; matches an existing CRM company by extracted
  email, then by normalized website, otherwise creates one and grants the
  `manufacturer` role. Catalogue manufacturers previously kept feeding the item
  form's dropdown as the old local list while the CRM Companies page's
  Manufacturers filter showed nothing.
- **`PhoenixKitCRM.CatalogueImport`** (#31). The supplier task's machinery
  extracted into one engine parameterized per flow; both mix tasks are thin
  wrappers and the supplier task keeps its public-for-testing surface as
  delegators.

### Fixed

- The backfill wrote a source row's `description` into the company's `metadata`
  map on the premise that a CRM company has no such column. It has one —
  migration V02 added it for these very rows — so the text was invisible to the
  company form and every `Company` consumer. Both flows now write the real
  column (post-merge review of #31).
- Manufacturer `logo_url` was dropped entirely. Migration V03 added
  `phoenix_kit_crm_companies.logo_url` so a company could carry the brand mark
  the catalogue's manufacturer rows held, and `PartyRoles.get_manufacturer/1`
  returns it to the catalogue's pickers — once a local row was hidden behind
  its imported party, every imported manufacturer lost its logo. It is now
  carried across (post-merge review of #31).
- Two source rows matching one CRM party (two brands on a shared domain or
  contact email) granted the role and then raised on the stamp, tripping V178's
  partial unique index and leaving the party listed alongside the still-visible
  unstamped local row — the split-brain that index exists to prevent. Such a row
  is now reported as `claimed-by-other` and left untouched, on the supplier path
  too (post-merge review of #31).

### Changed

- Dependency bump: `phoenix_kit` 2.13.8 → 2.13.17, `phoenix_kit_comments`
  0.4.3 → 0.4.5, plus `hammer`, `leaf` and `oban` lockfile updates.
- `PhoenixKitCRM.Schemas.PartyRole`'s moduledoc no longer states that the
  `manufacturer` role is never granted in bulk — the opt-in backfill above is
  now a sanctioned path. What still holds is that it is never granted
  implicitly or from a form.

## 0.8.1 - 2026-08-25

### Added

- **SchemaOwnerGuard** (#28). When `PGDATABASE` points the test suite at a
  shared Postgres database, `Ecto.Migrator`'s `schema_migrations` bookkeeping
  is keyed only by version number with no package namespace — another
  package's already-applied migration can silently mask this package's
  migration of the same number. The guard stamps an owner marker on
  `schema_migrations` after a successful boot and refuses (with a clear
  error) any future boot that finds a marker naming a different package,
  instead of silently colliding.

### Changed

- Dependency bump: `phoenix_kit` 2.13.7 → 2.13.8, `phoenix_kit_comments`
  0.4.2 → 0.4.3.

## 0.8.0 - 2026-08-24

### Added

- **Live company page** (#27). The Members roster, Interactions rollup, Events
  tab and Catalogue tab follow other sessions without a reload: contacts
  announce join / leave / rename on a per-company topic after commit; the page
  keeps a per-member interaction subscription set in sync with the roster and
  drops the previous company's subscriptions when the uuid changes; the
  Catalogue tab follows the catalogue module on the host PubSub (core's
  internal server never hears those broadcasts).
- **Tab intros** on the contact and company show pages — one line under each
  heading saying what the tab lists and how something gets into it. The
  Members tab's "New contact for this company" link opens the contact form
  with that company preselected.

### Changed

- Mirror resolution rebuilds the contact/company form from the resolved
  record (keeping the operator's unsaved draft on every other field) so Save
  cannot silently undo the choice just made. Organizations view swaps the
  rewritten user into its rows.
- CRM settings remounts after a role toggle so the sidebar re-reads the
  dashboard registry (which broadcasts badge updates only, never
  registrations).
- Role view reloads the user→contact map from `columns_saved/1` when the
  "CRM contact" column is ticked on.

### Fixed

- Contact Files tab's interaction attachment roll-up refreshes when an
  interaction is created or deleted elsewhere.
- List-members locale-apply preview recomputes while the modal is open, so
  the confirm number matches the flash.
- Comparison page: re-expanding a duplicate-email group re-queries both the
  rows and the group list / count badge. A pair that is no longer duplicated
  leaves the page instead of sitting at "2 contacts" over a one-row
  drill-down. Group keys are lowercased so a citext `GROUP BY` cannot flip
  `alice@x` / `ALICE@X` between queries and drop the expanded rows.
- Company Catalogue tab also refreshes on `:category` (a default column of
  the embedded items table). `:supplier` / `:manufacturer` / `:links` were
  already in the follow-up to #27.
- `delete_contact/1` and `set_primary_company/4` read the companies to
  notify inside their transactions under a row lock, so a concurrent
  membership is neither missed nor announced for a page that never showed it.
- Mirror resolution broadcasts the contact change once, after its own
  commit — not from inside the transaction.

## 0.7.2 - 2026-08-22

### Changed

- Contact and company show pages, plus the contacts / companies / lists /
  list-members filter strips, now use core's `<.nav_tabs variant={:border}>`
  instead of hand-rolled `tabs-border` markup (#24). Companion to
  phoenix_kit 2.13.6 (`:patch` passes through verbatim so Paths-prefixed URLs
  are not double-prefixed).
- `mix.lock`: phoenix_kit 2.13.6.

### Fixed

- **Catalogue tab 500 on first load** (#25). `column_picker_available?` and
  `catalogue_column_catalog()` were only computed from the column-picker
  event handlers, never from `handle_params`, so the first render of
  `?tab=catalogue` raised `KeyError` on every company.
- **Raw-binary uuid leaking into company metadata on supplier import** (#26).
  `fetch_suppliers/2` reads catalogue rows with raw SQL, so Postgrex returns
  a `uuid` column as a 16-byte binary; that binary could not encode as JSONB
  and every row that needed a new CRM company failed on INSERT.
  `process_supplier_row/4` now also normalizes uuids, so callers other than
  the mix-task read path cannot reintroduce the same failure.
- The catalogue-presence probe in `test_helper.exs` now releases its sandbox
  owner in `after`, so a failed probe cannot leak a checked-out connection.

### Added

- `{:rustler, ">= 0.0.0", optional: true}` so `MDEX_NATIVE_BUILD=1` can
  compile `mdex_native` from source (same declaration phoenix_kit carries)
  (#25).

## 0.7.1 - 2026-08-21

### Added

- **`manufacturer` party role**, alongside `supplier` / `customer` / `partner`
  (#23). Granted the same way as the others; a company or contact can hold
  `supplier` and `manufacturer` at once — the case the shared role table
  exists for.
- **Roles now carry a validity window.** `valid_from` / `valid_to` used to be
  decorative — every query filtered on `is_active` alone, so a role stamped
  with an expired `valid_to` still resolved as live forever. Every role query
  now goes through `PartyRoles.in_force/1`, so an out-of-window role stops
  resolving even while `is_active` stays true, and re-granting a lapsed role
  starts a fresh tenure instead of silently returning the stale row.
- **Batch party resolution**: `get_suppliers/1`, `get_manufacturers/1`, and
  `list_parties_with_role/2` (with `list_suppliers/1`, `list_manufacturers/1`,
  `list_customers/1` wrappers) resolve many party uuids in one pair of
  queries instead of one call per row — the N+1 a catalogue page rendering
  100 items would otherwise hit.
- **A Catalogue tab on the company page** (#23), shown when the catalogue
  module is installed *and* enabled. Lists items this company supplies or
  manufactures, with a column picker and a warning banner when items still
  reference a role the company no longer holds. Soft-dependency guarded
  (`Code.ensure_loaded?` + `apply/3`) — the CRM has no compile-time
  dependency on the catalogue.
- `Company` gained `description` and `logo_url` — the fields the catalogue's
  own supplier/manufacturer rows used to carry, now that those parties are
  managed here.
- A V04 migration adds a `CHECK` constraint on the role vocabulary and a
  partial unique index (`roleable_uuid`, `role`) `WHERE is_active`, so a
  party can hold at most one active row per role — closing a state
  `get_supplier/1` previously had to defend against with `limit(1)`. Legacy
  `client` rows (pre-rename) are normalized to `customer` first, since
  `ADD CONSTRAINT` validates existing rows.

### Fixed

- **`get_manufacturer/1` and its batch/list counterparts now return
  `logo_url`.** V04's own `description`/`logo_url` addition to `Company` was
  meant to let the catalogue read a manufacturer's brand mark from CRM, but
  none of the federation resolvers included the field — it was captured on
  the company form and reachable by nothing.
- Removed seven `priv/gettext` catalog entries (`"Item"`, `"Their code"`,
  `"Unit cost"`, `"Lead time"`, `"primary"`, `"%{n} d"`, `"SKU"`, with real
  Estonian and Russian translations) that no `gettext/1` call in this repo
  produces.
- `phoenix_kit_crm.import_suppliers_from_catalogue`: raw-SQL uuid parameters
  are now dumped to their 16-byte binary form before use (`Ecto.UUID.dump/1`)
  and uuid columns read back from raw SQL are loaded to text before display
  (`Ecto.UUID.load/1`) — both directions previously raised on a row that had
  actually been linked.

### Changed

- Dependency updates (`mix.lock`): `phoenix_kit` 2.13.4, `phoenix` 1.8.12,
  `phoenix_live_view` 1.2.10, and routine bumps to `ecto`, `bandit`, `swoosh`,
  `req`, `tesla`, and others.

## 0.7.0 - 2026-08-14

### Added

- **Manual two-way mirror between CRM records and system users** (#22).
  Company ↔ organization-user (via a new optional
  `phoenix_kit_crm_companies.user_uuid`) and Contact ↔ person-user (building on
  the existing `contacts.user_uuid`). Every direction is an explicit admin
  action — **Create mirror**, **Link existing**, **Unlink** — available from both
  sides, alongside the existing `allow_login` checkbox rather than replacing it.

  **Nothing is automatic:** no PubSub, no background sync. The form you act from
  is the master, and when a mirrored field diverges a per-field conflict modal
  asks which side to keep instead of silently overwriting; a blank field on the
  target is simply filled from the master. `resolve` recomputes the diff fresh at
  submit time, so a stale selection or an out-of-band edit cannot drive a bad
  write, and every write touching two records runs in one transaction.

  `user_uuid` is never cast from form params on either schema — only through a
  dedicated `link_user_changeset/2`, preserving the invariant `Contact` already
  had.

- **The module now owns its migrations** (`migration_module/0` →
  `PhoenixKitCRM.Migrations`), following the `phoenix_kit_legal` precedent. **V01**
  idempotently adopts the 10 `phoenix_kit_crm_*` tables the core chain
  historically created (`CREATE TABLE IF NOT EXISTS`, shape-identical, a no-op on
  existing installs) and adds the one genuinely new object: `companies.user_uuid`
  (FK → `phoenix_kit_users(uuid)` `ON DELETE SET NULL`) with a **partial** unique
  index, so any number of companies may be unlinked while a linked user maps to
  at most one. Version tracked by a `crm_schema:1` `COMMENT ON TABLE`; `down/1`
  never drops a table, and a committed test pins that.

  Note for hosts: because the column is not in core's manifest,
  `mix phoenix_kit.repair` reports it as an **info-level** `extra_object`. Repair
  takes no action on it — it will not be dropped.

### Changed

- Dependency updates: `phoenix_kit` 2.4.0. The `~> 2.0` pin is unchanged — nothing
  here uses core's new `Slug.put_slug/3`.

## 0.6.1 - 2026-08-11

### Fixed

- **The remaining untranslated Estonian and Russian strings are filled in**
  (#21). A large block of msgids had empty `msgstr` values, so those parts of
  the CRM rendered in English inside an otherwise translated UI.

### Changed

- **The CRM page subtitle now says what the module is.** "Companies, contacts
  and the roles that can reach them" became "Customer relationship management —
  companies, contacts and the roles that can reach them", so the page names
  itself for anyone who has not met the abbreviation.

- Dependency updates (`phoenix_kit` 2.2.0, `phoenix_kit_comments` 0.4.0,
  `phoenix` 1.8.10, `hackney` 4.7.3).

## 0.6.0 - 2026-08-10

### Changed

- **⚠️ Requires `phoenix_kit ~> 2.0`.** The core pin moved to `~> 2.0`, so this
  release no longer resolves against core 1.7.

  Core 2.0.0 squashes the migration chain into a single `V135` baseline and makes
  V135 the chain's floor: `mix ecto.migrate` now *refuses* on a database below it
  rather than migrating. Check `mix phoenix_kit.status` **before** upgrading. A
  host below V135 must install `phoenix_kit 1.7.236` — the migration bridge, the
  last release carrying the full pre-squash chain — migrate until the reported
  version is at least V135, and only then move to 2.0.

  This package does not call migration internals, so the change is the pin
  itself.

- `phoenix_kit_comments` raised to `~> 0.3` in step. Its 0.3.0 is the first
  release requiring core 2.0, so the old `~> 0.2.6` pin could only have resolved
  a comments that still required core 1.7 — an unsatisfiable set alongside
  `phoenix_kit ~> 2.0`. 0.3.0 is also a **security release** (stored XSS in
  comment bodies); see its CHANGELOG.

## [0.5.0] - 2026-08-09

### Added

- **Client tab for the `phoenix_kit_projects` hub.** `PhoenixKitCRM` now
  answers `phoenix_kit_project_extensions/0` — the hub's duck-typed, one-way
  provider contract, so there is no dependency on the projects package in
  either direction. A project links one CRM company through per-instance
  config (`company_uuid`, no FK), and the contributed tab
  (`PhoenixKitCRM.Web.ProjectClientLive`) renders that company, its member
  contacts and their most recent interactions read-only, with link-outs into
  the CRM admin. The extension declares `module_key: "crm"`, so the hub
  requires the CRM permission of anyone who sees the tab, and `[:view]`, so
  the hub hands it no write surface.
- `PhoenixKitCRM.Companies.company_options/0` — untrashed companies as
  `%{value:, label:}` picker options. It backs the extension's company
  select; it is public and stable for any sibling module that wants the same
  picker.
- `Interactions.list_for_contacts/2` accepts a `:limit`. The arity-1 form is
  unchanged for callers that legitimately want the whole rollup.

### Fixed

- The Client tab crashed on any project whose linked company had at least one
  logged interaction: the timeline read `interaction.kind`, and the schema
  field is `interaction_type`, so rendering raised `KeyError`. Because the hub
  renders contributed tabs as nested `live_render`s, that took the host
  project page down with it. The badge now shows the same gettext-backed
  `Interaction.type_label/1` the CRM interaction timelines use.
- A company trashed in CRM no longer presents as the project's live client —
  config-based linkage has no FK to cascade, so the card now carries a
  `Trashed` badge rather than silently showing a soft-deleted company.
- The tab is translatable. It set the session locale and then rendered
  hardcoded English, including a hand-rolled plural for the member count;
  every string is now gettext, and the count is a real `ngettext` (Estonian
  and Russian plural rules are not English's).
- The recent-interactions read is capped in the query. It previously read
  every interaction of every member contact, with `:contact` and `:parties`
  preloaded, and discarded all but the newest five in memory.

### Changed

- The extension's `company_uuid` config field is a `:select` over
  `company_options/0` instead of a free-text "Company UUID" — linking a client
  is picking a name, not pasting a uuid copied off the company page.
- `ProjectClientLive` uses `use PhoenixKitWeb, :live_view` like every other
  LiveView in this module (AGENTS.md names the convention explicitly), and
  defers its CRM reads to the connected mount, painting a skeleton on the
  disconnected pass. The hub renders a landing extension tab in the project
  page's dead render too, so the reads previously ran twice per load.
- Dropped eight unused entries from `mix.lock` (igniter and its tree), left
  behind by a dependency upgrade — `mix precommit` fails on them via
  `deps.unlock --check-unused`.

## [0.4.1] - 2026-07-31

### Fixed

- The Comparison route was declared twice — once by its `admin_tabs/0` entry
  (which core turns into a route) and once explicitly in
  `PhoenixKitCRM.Routes` — so every host router compiled with two
  "this clause cannot match because a previous clause matches the same
  pattern" warnings, which fails a host running
  `mix compile --warnings-as-errors`. The explicit declaration is gone.

### Changed

- Following from that fix, the generated path helper for the Comparison page is
  now `:admin_crm_comparison` (was `:crm_comparison` / `:crm_comparison_locale`).
  Routing itself is unchanged — same path, LiveView, action, pipeline and
  `live_session`, in both the root and the `/:locale` scope — and this matches
  how the other list-index tabs (Contacts, Companies, Lists) already resolve.
  A host calling the old helper by name must switch to `:admin_crm_comparison`
  or to `PhoenixKitCRM.Paths.comparison/0`.

### Added

- A regression guard for the above: `PhoenixKitCRM.Routes` is now asserted to
  declare no path that an `admin_tabs/0` / `settings_tabs/0` entry already
  generates a route for, so a re-introduced duplicate fails this module's own
  suite instead of the host's compile.

## [0.4.0] - 2026-07-29

### Upgrade note — run the party-role data migration

The commercial party role `client` is now `customer`. Rows written by 0.2.x /
0.3.x keep `role = "client"` and are invisible to the renamed code: absent
from the Customers filter, absent from the company/contact role checkboxes,
and rendered as a raw grey badge. Rewrite them once per database:

```bash
mix phoenix_kit_crm.rename_client_role           # dry-run: reports the count
mix phoenix_kit_crm.rename_client_role --apply   # rewrite
```

The task is idempotent and a no-op on databases that never granted the role.

### Added

- **`Compare` admin tab** (`/admin/crm/comparison`) — contacts subscribed to
  every one of several selected lists (PR #17).
- **Contact ⇄ login-account linkage** (PR #17): a `CRM contact` column on the
  per-role users table linking to the matching contact, and a real link from a
  contact's Overview to its login account.
- **Orders tab on the contact profile**, populated by the host application's
  optional `Andi.CRMBridge` and hidden entirely when that bridge is absent
  (PR #17).
- **CRM landing page** — company / contact / interaction / list counts, each
  linking to the page that manages it, plus a clearer "Portal access" section
  for the PhoenixKit roles that may open the CRM (PR #17).
- `mix phoenix_kit_crm.rename_client_role` — the `client` → `customer` data
  migration described above.
- `PhoenixKitCRM.Contacts.map_by_user_uuids/1`,
  `PhoenixKitCRM.Lists.count_lists/1`,
  `PhoenixKitCRM.Interactions.count_interactions/0`, and
  `PhoenixKitCRM.PartyRoles.{rename_legacy_client_roles/0,
  count_legacy_client_roles/0}`.

### Changed

- **`client` → `customer`** throughout `PartyRole`, the contacts/companies role
  filters and the role labels/badges (PR #17). See the upgrade note above.
- **UI standardisation** (PR #17): page wrappers no longer clamp to
  `max-w-*`, `phx-click` checkboxes use core's `<.checkbox>`, list-members
  pagination uses `join` styling, and clickable table rows use core's
  `<.row_link>` stretched-link overlay instead of a `phx-click` handler. This
  raises the `phoenix_kit` floor to `>= 1.7.219`, the first release shipping
  `PhoenixKitWeb.Components.Core.RowLink`.
- The `Compare` tab now sorts directly after `Lists` in the sidebar rather than
  after `Organizations`.

### Fixed

- **The `CRM contact` column issued one query per table row, inside `render/1`**
  — so every re-render (opening the column modal, toggling card/table view)
  re-ran the whole set, not just the initial load. It is now a single batched
  lookup per page load, skipped entirely when the column isn't selected.
- **A row's stretched link could collapse onto a single cell.** `relative` on
  the `crm_contact` cell made that cell the row-link overlay's positioned
  ancestor whenever the user ordered it first, so the row stopped being
  clickable. The link inside the cell lifts itself above the overlay instead.
- **The host order bridge was queried on every contact-profile tab switch**,
  not just the Orders tab, and was not rescued — an exception in host code took
  down the whole profile rather than one tab.
- **The Overview "Lists" count included archived lists** while the Lists page it
  links to opens on Active, so the card disagreed with the page one click later.
- The CRM landing page no longer prints a specific host application's backfill
  mix task, which does not exist in any other consumer of this package.

## [0.3.3] - 2026-07-20

### Fixed

- **Test suite** — `contact_delete_counters_test.exs` ran a real
  `ALTER TABLE ... DROP CONSTRAINT` inside a sandboxed transaction while
  marked `async: true`, holding a table-level `ACCESS EXCLUSIVE` lock on
  `phoenix_kit_crm_list_members` against other async files reading/writing
  that same table concurrently — the rare "1 failure in 8 full-suite runs"
  deadlock flake (`40P01 deadlock_detected`). The file is now `async: false`
  (PR #16). Test-only change; no published package content is affected.

## [0.3.2] - 2026-07-20

### Fixed

- **`Lists.recount_list/1`** raised if the list row it was recounting was
  deleted concurrently between the caller loading it and the recount's own
  `UPDATE` — a narrower race left open by 0.3.1's fix. It now returns
  `:missing` instead of raising, and `Contacts.delete_contact/1`'s recount
  step tolerates it: a moot counter on an already-deleted list no longer
  rolls back the whole contact deletion (PR #15).

## [0.3.1] - 2026-07-19

### Fixed

- **`Contacts.delete_contact/1`** permanently overcounted a list's
  `subscriber_count` — the FK cascade on `phoenix_kit_crm_list_members`
  removes membership rows at the DB level when a contact is hard-deleted,
  bypassing `Lists.remove_from_list/2`'s atomic counter decrement (that
  path only fires on a live status flip). Deleting a contact still
  `"subscribed"` on a list left the count permanently stuck one too high.
  `delete_contact/1` now snapshots the contact's subscribed lists and
  recounts each one (`Lists.recount_list/1`) in the same transaction as
  the delete (PR #14).

## [0.3.0] - 2026-07-19

Stage 3 of the restructuring plan (PR #13): CRM contact lists, a CSV/text
account importer, per-list locale with bulk-apply, contact opt-out/consent,
and a duplicate-email/list-overlap comparison screen. Requires
`phoenix_kit >= 1.7.203` (the core migration shipping
`phoenix_kit_crm_lists`/`phoenix_kit_crm_list_members` and the CRM broadcast
source columns on newsletters).

### Added

- **`PhoenixKitCRM.Lists`** — named, sluggable contact lists
  (`active`/`archived`), soft-deleted memberships (`subscribed` / `pending` /
  `removed`, never hard-deleted), a maintained `subscriber_count` cache, and
  contact-level opt-out/consent (`opted_out_at` + an append-only `consent`
  log) that applies across every list a contact belongs to. Every
  list/membership mutation broadcasts over `crm:lists` for live subscriber
  counters and admin-UI refresh.
- **`PhoenixKitCRM.Lists.Import`** — CSV (header row, `email`/`name`/
  `company`/`locale` columns) and plaintext (one email per line) import,
  with a no-write dry-run preview and a chunked real run (200 rows/message)
  so a large file doesn't block the LiveView process. Classifies every row
  (`imported` / `already_in_list` / `unsubscribed` / `duplicate_in_file` /
  `no_email` / `invalid_email`); idempotent re-import creates zero duplicate
  contacts.
- **Per-list locale + bulk-apply**: a list can carry a content-language tag,
  bulk-applied to its subscribed members' contacts in `:missing_only`
  (default) or `:all` (overwrite) mode, with a preview of how many contacts
  each mode would touch before confirming.
- **Comparison screen** (`/admin/crm/comparison`): directory-wide duplicate
  emails (expandable to the actual contacts) and cross-list overlap (2+
  lists → contacts subscribed to all of them). Read-only — no merge/remove
  actions.
- Search + pagination on the existing Contacts, Companies, and
  `PartyRoles.list_{companies,contacts}_with_role` listings (previously
  unpaginated, full-table).
- `nimble_csv` dependency for CSV parsing (pure Elixir, already resolved
  transitively via `phoenix_kit`).

### Fixed

- `ComparisonLive`, `ListMembersLive`, and `ListImportLive` queried the
  database directly in `mount/3`, which Phoenix invokes twice per page visit
  (disconnected HTTP render + connected LiveSocket mount) — doubling a
  full-table duplicate-email aggregate scan on every comparison-page visit
  and doubling a primary-key list lookup on the two per-list pages. Moved
  into `handle_params/3`, matching the pattern this PR's own `ListFormLive`/
  `ListsLive` (and the pre-existing `ContactShowLive`) already used
  correctly.
- `phoenix_kit` dependency floor was `>= 1.7.197`, below **1.7.203** — the
  version that actually first shipped core migration V152
  (`phoenix_kit_crm_lists`/`phoenix_kit_crm_list_members`). Installing this
  package at its own previously-stated floor would compile and boot, then
  crash the first time any Lists/Comparison page loaded
  (`relation "phoenix_kit_crm_lists" does not exist`). Floor corrected to
  `>= 1.7.203`.

### Notes

- Postgres was not available in this release's build environment;
  `:integration` (DB/LiveView) tests auto-excluded per this repo's
  documented stance — only unit tests ran (90 passed, 0 failures). The full
  `ComparisonLiveTest`/`ListMembersLiveTest`/`ListImportLiveTest` suites
  (which exercise the `mount/3` → `handle_params/3` fix above end-to-end)
  are expected to run against a real core checkout before this reaches
  production installs.
- See `dev_docs/pull_requests/2026/13-crm-contact-lists/CLAUDE_REVIEW.md`
  for the full post-merge review.

## [0.2.5] - 2026-07-17

First release of the CRM v2 party-roles work (PRs #9-#12): companies and
contacts can now hold commercial `supplier`/`client`/`partner` roles, schemas
carry `PhoenixKit.SchemaPrefix` for named-schema (`--prefix`) installs, and a
one-time backfill task migrates catalogue suppliers into CRM. Requires
`phoenix_kit >= 1.7.197` (the core migration shipping
`phoenix_kit_crm_party_roles` and `phoenix_kit_cat_suppliers.crm_company_uuid`).

### Added

- **`PhoenixKitCRM.PartyRoles`** — grant/revoke `supplier`, `client`, `partner`
  roles on a company or contact (soft-ref polymorphic rows, idempotent grant,
  revoke keeps history instead of deleting). Roles checkboxes on both
  company/contact forms; role badges + filter tabs on both list pages.
  Mutations log `crm.party_role_granted` / `crm.party_role_revoked` with the
  acting user's `actor_uuid`.
- **`mix phoenix_kit_crm.import_suppliers_from_catalogue`** — one-time,
  dry-run-by-default backfill: matches each `phoenix_kit_cat_suppliers` row to
  an existing CRM company by email then normalized website, creates a company
  otherwise, grants the `supplier` role, and stamps `crm_company_uuid` back
  onto the catalogue row. Idempotent; guarded against a missing catalogue
  table or an out-of-date core (`crm_company_uuid` column absent).
- `use PhoenixKit.SchemaPrefix` on every table-backed schema (`RoleSetting`,
  `Company`, `CompanyMembership`, `Contact`, `Interaction`, `InteractionParty`,
  `UserRoleViewConfig`, `PartyRole`) — a no-op unless the host app configures
  `:phoenix_kit, :prefix`. A conformance test enforces it repo-wide.
- `dev_docs/plans/2026-07-12-crm-v2-parties-suppliers-clients.md` — the design spec this
  release implements Phases 1 and 3 of (Phase 2's catalogue-side resolver and
  Phase 4's client/warehouse seam are future work).

### Changed

- Involved-parties search (`interactions_component.ex`) switched from a
  hand-rolled `PartyPicker` JS hook to core's `<.search_picker>` component;
  the old hook's static asset was deleted.
- `phoenix_kit` dependency floor raised `~> 1.7 and >= 1.7.189` →
  `>= 1.7.197`.

### Fixed

- Party-role grant/revoke activity log entries now record the acting user's
  `actor_uuid` instead of always logging `nil`.
- `ContactFormLive`'s partial-role-failure path re-reads persisted role state
  from the DB before re-rendering (was showing stale checkbox state;
  `CompanyFormLive` already did this correctly).
- Supplier-import email matching lowercases both sides of the comparison (works
  whether the core migration has promoted the column to `citext` or not),
  excludes trashed companies, and resolves duplicate emails to the oldest
  match instead of raising; website matching lowercases before stripping the
  scheme/`www.` prefix so uppercase stored URLs normalize the same as the
  Elixir-side helper.
- Supplier-import per-row processing: a grant/stamp/match failure on one row
  records an `:error` row and the run continues instead of aborting — the
  report always prints. The report's `errors:` total previously only counted
  failed company-creation (`:error_creating`), silently dropping these
  rescued-exception rows from the summary; it now counts both.
- `mix dialyzer` — added `:mix` to `plt_add_apps` (`mix.exs`). The supplier
  backfill task is this repo's first file under `lib/mix/tasks/`, and without
  `:mix` in the PLT, dialyzer couldn't resolve `Mix.Task`'s callbacks or
  `Mix.shell/0`/`Mix.Task.run/1`, failing the release gate.
- `mix credo --strict` — a test call site spelled out the task's fully
  qualified module name instead of using the alias already in scope,
  tripping Credo's nested-module-aliasing check and (like the dialyzer issue
  above) failing the release gate.

### Notes

- Integration tests (the CRM DB round-trips, including all of
  `party_roles_test.exs` and the supplier-import task's DB-backed cases)
  could not run in this release's build environment (no Postgres available);
  per this repo's documented stance they auto-exclude and only the pure-logic
  unit tests ran. They're expected to run in CI / against a real core
  checkout before this reaches production installs.
- Review docs: `dev_docs/pull_requests/2026/{10-crm-party-roles,
  11-schema-prefix,12-import-suppliers-backfill}/CLAUDE_REVIEW.md`.

## [0.2.4] - 2026-06-28

Post-merge review fixes for the interaction-tracker buildout (PR #8) —
correctness, authorization, and performance hardening. No changes to the stable
public surface (`RoleSettings`, `UserRoleView`, `ColumnConfig`).

### Fixed

- `version/0` now reports the package version (it was stale at `0.1.0`); a test
  keeps it in sync with `mix.exs`.
- Company rosters and the company interactions rollup no longer include
  soft-deleted contacts — `Companies.list_memberships/1` excludes trashed members.
- Avatar selection is authorization-scoped: `Attachments.set_avatar/3` only
  accepts an image that belongs to the record's own `Images` folder, so a forged
  event can't point a record's avatar at an arbitrary file.
- Contact/company search escapes the `% _ \` LIKE metacharacters and strips null
  bytes — a literal `%` no longer matches everything, and a null byte can't crash
  Postgres.
- `Contacts.get_by_user_uuid/1` and both `list_by_uuids/1` tolerate malformed
  UUIDs (return `nil`/`[]`) instead of raising an `Ecto.Query.CastError`.
- `Interactions.update_interaction/4` no longer wipes the involved parties when
  none are passed (the default is now "keep"), and preserves each party's frozen
  profile snapshot across an edit instead of re-deriving it from current data.

### Changed

- Composer file uploads are restricted to a curated type allowlist (no inline
  `html`/`svg`/`xml`) with an explicit 25 MiB per-file cap, instead of
  `accept: :any` with the 8 MB default.
- Removed duplicate/needless queries: the contact-form company list and the
  role-view column metadata no longer load in `mount/3` (which runs twice); the
  column modal only queries when open; and the media + company-interactions
  components guard their `update/2` reloads (the contact interactions feed still
  live-refreshes via PubSub).
- The PartyPicker JS hook clears its staging fallback timer on `destroyed()`.

### Internal

- Dialyzer is clean again: fixed two warnings in the PR #8 code and added a
  scoped `.dialyzer_ignore.exs` for the Gettext/Expo opaque-type false positive
  in the generated Gettext backend.

## [0.2.3] - 2026-05-25

Incremental i18n coverage plus a dependency refresh. No API changes; the
only user-visible behaviour change is the CRM settings tab sort position.

### Added

- Localized the remaining CRM admin page bodies onto the package-owned
  `PhoenixKitCRM.Gettext` backend — `CRMLive` (`CRM`, `Enabled`, `Disabled`),
  `SettingsLive` (page title, headings, helper text, flash messages), and the
  `ColumnManagement` macro flash messages (`Columns updated`,
  `Failed to save columns`). All `Gettext.gettext(PhoenixKitWeb.Gettext, …)`
  long-form calls converted to the short `gettext()` macro. After this release
  there are no references to the host app's `PhoenixKitWeb.Gettext` backend
  left in `lib/`. Full `en`/`ru`/`et` coverage for the new msgids.
- Completed the Estonian catalogue — the 16 previously empty column-customization
  msgids (`Apply`, `Cancel`, `Customize columns`, `Drag to reorder`, `Selected`,
  `Available`, …) are now translated; `et/default.po` is 28/28.

### Changed

- CRM admin sidebar tab `priority` `650 → 924`, repositioning the entry within
  the admin settings group.
- Dependencies refreshed — `phoenix_kit` `1.7.106 → 1.7.120`, `ecto`/`ecto_sql`
  `3.13 → 3.14`, plus patch/minor bumps across `bandit`, `finch`, `plug`,
  `postgrex`, `req`, `swoosh`, `tesla`, `igniter`, and others.
- Tightened the `precommit` alias to `compile --force --warnings-as-errors`,
  `deps.unlock --check-unused`, and `quality.ci`.

### Documentation

- `PhoenixKitCRM.Web.ColumnManagement` moduledoc now lists the host requirement
  to `use Gettext, backend: PhoenixKitCRM.Gettext` (the injected flash messages
  call the bare `gettext/1` macro, kept as a macro so `mix gettext.extract`
  sees the strings).

## [0.2.2] - 2026-05-09

### Added

- Per-module Gettext backend (`PhoenixKitCRM.Gettext`) with `en`/`ru`/`et` catalogues for all admin sidebar tab labels (`CRM`, `Overview`, `Organizations`) and UI strings in `ColumnModal` and `CellFormat`. Requires `phoenix_kit` release that ships the `gettext_backend` Tab API ([BeamLabEU/phoenix_kit#522](https://github.com/BeamLabEU/phoenix_kit/pull/522)); on older releases tabs render raw English (graceful degradation).
- All `use Gettext, backend: PhoenixKitWeb.Gettext` references in `PhoenixKitCRM` replaced with the module-owned `PhoenixKitCRM.Gettext` backend — the package no longer depends on the host app's Gettext module.
- Column header translations for the role and Organizations table views — `Email`, `Username`, `Full Name`, `Status`, `Registered`, `Last Confirmed`, `Location`, `Organization`, `Contact`. These labels live in `ColumnConfig` module attributes and are translated at runtime via `Gettext.gettext/2`; msgids are maintained manually in `priv/gettext/default.pot` (alongside the Tab labels) since `mix gettext.extract` only sees `gettext()` macro call sites. Full `en`/`ru`/`et` coverage.

## [0.2.1] - 2026-05-05

Bug fixes and performance hardening from the PR #4 retrospective review:
LiveView lifecycle correctness on the CRM landing page, an N+1 query
collapse, and a per-cell render hot-path optimization. No breaking
changes — patch release.

### Fixed

- **CRMLive lifecycle.** Role-stat loading moved out of `mount/3`
  (which fires twice per connect — HTTP + WebSocket) into
  `handle_params/3` gated on `connected?/1`. Eliminates duplicate
  queries on every CRM landing-page render.
- **N+1 across enabled roles.** New
  `PhoenixKitCRM.RoleSettings.list_enabled_with_user_counts/0` issues
  a single GROUP BY with a left join over `RoleAssignment`, replacing
  one `Roles.count_users_with_role/1` round-trip per role. Roles with
  zero users still surface (count = 0) thanks to the left join.
- **Per-cell `available_columns/1` recomputation.** Custom-cell render
  no longer rebuilds the full `[{id, meta}]` list per cell. Views
  compute `ColumnConfig.column_metadata_map/1` once per render and
  pass the resolved map through `render_cell/3`, `card_field/3`,
  `column_label/2`, and `CellFormat.render_custom_cell/3`.
  `ColumnModal` does the same lookup once at the top of the function
  component.
- **Unguarded `field["key"]` in custom-field columns.** Malformed
  custom field definitions (no `"key"`) no longer crash the page with
  `ArgumentError: argument for <> is not a binary` — they're filtered
  upstream of the `Enum.map`.
- **Gettext call-style consistency in `CRMLive`.** Switched long-form
  `Gettext.gettext/dngettext(PhoenixKitWeb.Gettext, …)` to the short
  `gettext/ngettext` already in scope via
  `use PhoenixKitWeb, :live_view`, matching `RoleView` /
  `OrganizationsView`.

### Added

- `PhoenixKitCRM.ColumnConfig.column_metadata_map/1` — flat
  `%{column_id => meta}` map for callers that need lookup-by-id without
  rebuilding the available-columns list per call.
- `PhoenixKitCRM.RoleSettings.list_enabled_with_user_counts/0` — single
  GROUP BY query for the CRM overview.

### Changed

- `PhoenixKitCRM.Web.CellFormat.render_custom_cell/3` second arg is
  now a `column_meta` map (not a scope). Internal callers within CRM
  are updated; `CellFormat` was introduced in 0.2.0's PR #4 follow-ups
  and has not been released until now, so no upgraders are affected.
- Dependencies refreshed via `mix deps.update --all`: `bandit`, `ecto`,
  `jason`, `leaf`, `phoenix`, `phoenix_kit`, `phoenix_live_view`,
  `postgrex`. Patch / minor only — no constraint changes in `mix.exs`.

## [0.2.0] - 2026-05-04

Companies → Organizations pivot, i18n foundation, LiveView lifecycle
correctness, and a runtime-crash hotfix. The `Companies` placeholder is
replaced with a real `Organizations` subtab that lists users whose
`account_type = "organization"`. All user-facing strings are routed
through `gettext`. Six public-API renames (scope atom, setting key,
module, path, tab id, `Paths` helper) make this a breaking release.

### Breaking

- **Scope rename** — `:companies` → `:organizations` everywhere
  (`PhoenixKitCRM.UserRoleView.scope/0`, `ColumnConfig` keys,
  `UserRoleViewConfig` rows). `scope_from_string/1` keeps a fallback
  that decodes the legacy `"companies"` string to `:organizations`
  with a `Logger.warning` so existing DB rows don't crash on read —
  host apps should plan a one-shot data migration to rewrite stored
  scope strings.
- **Setting key rename** — `crm_companies_enabled` →
  `enable_organization_accounts`. The Companies-feature toggle on the
  CRM settings page is removed; visibility of the Organizations
  subtab is gated on the PhoenixKit-wide
  `enable_organization_accounts` setting instead.
- **Module rename** — `PhoenixKitCRM.Web.CompaniesView` →
  `PhoenixKitCRM.Web.OrganizationsView`. Host apps with custom
  `live_view:` overrides need to update.
- **Route rename** — `/admin/crm/companies` →
  `/admin/crm/organizations`. Bookmarks and external links break.
- **Tab id rename** — `:admin_crm_companies` →
  `:admin_crm_organizations` in `PhoenixKitCRM.admin_tabs/0`.
- **Path helper rename** — `PhoenixKitCRM.Paths.companies/0` →
  `PhoenixKitCRM.Paths.organizations/0`.

### Added

- **`Organizations` subtab** — real LiveView (replaces the legal-entity
  placeholder) listing users typed as organizations via
  `PhoenixKit.Users.Auth.list_organizations/0`. Per-user column config,
  card/table view toggle, navigation to the PhoenixKit core user view
  on row click.
- **`PhoenixKitCRM.Paths.user_view/1`** — centralized helper for
  navigating to PhoenixKit core's user-view page from CRM tables.
  Empty-string guard raises `ArgumentError`.
- **i18n foundation** — `use Gettext, backend: PhoenixKitWeb.Gettext`
  wired into module-level code. All flashes, page titles, admin tab
  labels, modal UI strings, table headers, empty states, and column
  labels go through `gettext/1`. `ngettext` for the user-count plural.
  Russian column labels in the legacy Companies schema converted to
  English msgids; `ColumnConfig.translate_labels/1` applies `gettext`
  once at the access point so all consumers see translated labels. No
  `priv/gettext/` shipped — translations remain the host app's
  responsibility (matches sibling-module convention).
- **Whole-row click navigation** — table rows in `RoleView` and
  `OrganizationsView` are clickable and navigate to the user-view page
  via `phx-click="navigate_to_user"`.
- **Integration tests (+25)** — `role_settings_integration_test.exs`
  and `user_role_view_integration_test.exs` exercise real DB
  round-trips for upsert, scope isolation, and cross-scope rejection.
  Tagged `:integration` for opt-in.
- **GitHub Actions CI workflow** — first CI workflow in the
  `phoenix_kit_*` family. Caches `deps/`, `_build/`, `priv/plts/` on
  `mix.lock`. Runs `compile --warnings-as-errors`, `quality.ci`
  (format check + credo --strict + dialyzer), and `mix test`.

### Changed

- **LiveView lifecycle (`mount/3` + `handle_params/3` split)** —
  `RoleView` and `OrganizationsView` keep gates in `mount/3` and move
  data loading into `handle_params/3` under `if connected?(socket)`.
  At most one DB query per connected mount (eliminates the duplicate
  query from the static-render pass).
- **`RoleSettings.list_eligible_roles/0`** — filter switched from
  fragile name-match (`role.name in ["Owner", "Admin"]`) to the
  boolean `role.is_system_role`.
- **`ColumnConfig.available_columns/1`** — labels are now translated
  via `gettext` at the access point, so modal/header/card consumers
  all see the translated string.
- **Admin tab paths standardized to absolute form** — every CRM
  module tab path is now absolute (`/admin/crm/...`). Hotfixes a
  runtime crash where `Tab` registrations via
  `Registry.register/2` (used for role subtabs) bypassed
  `Tab.resolve_path/2` and surfaced `RuntimeError: Url path must
  start with "/"` from `Routes.path/2`.
- **HEEx `:if` migration** — `<%= if %>` blocks in `ColumnModal`
  replaced with `:if={...}` attributes (better diffing, statically
  analyzable).
- **Status badges** — raw HTML `<span class="badge ...">` replaced
  with the `PhoenixKitWeb.Components.Core.StatusBadge` component
  (consistent styling, theme-aware).
- **`Paths.role/1`** — empty-string input now raises
  `ArgumentError` instead of producing a malformed URL.

### Fixed

- `mount/3` no longer issues database queries (was called twice per
  initial load: HTTP + WebSocket).
- Sidebar render no longer crashes when role subtabs are registered
  via `Registry.register/2` with relative paths.
- `Paths.user_view/1` line wrapped to satisfy
  `mix format --check-formatted` (post-merge cleanup).

### Notes

- The CHANGELOG 0.1.0 entry forecast that *"the Companies legal-entity
  schema lands in 0.2.x."* The actual 0.2.0 release pivots away from
  legal-entity modeling and toward listing already-typed organization
  user accounts. The legal-entity schema remains future work,
  un-scheduled.
- Per-role uuid-aware columns are still scaffolded (the
  `available_columns/1` clause pattern-matches the role uuid away);
  picking up uuid-keyed customization is out of scope here.
- Five non-blocking review observations are recorded in
  `dev_docs/pull_requests/2026/2-cleanup-i18n-hotfix/POST_MERGE_FEEDBACK.md`
  for follow-up PRs.

## [0.1.0] - 2026-04-30

First public release of the CRM module for PhoenixKit. Implements the
`PhoenixKit.Module` behaviour for auto-discovery; ships an admin
sidebar tab with Overview, optional Companies subtab, per-role user
listings, and a settings page. Most of the moving pieces are
backbone — the Companies legal-entity schema is a deliberate
placeholder, ready to land in 0.2.x.

### Added

- **Module behaviour & auto-discovery** — `PhoenixKitCRM` implements
  `PhoenixKit.Module`: `module_key/0`, `module_name/0`, `enabled?/0`,
  `enable_system/0`, `disable_system/0`, `version/0`,
  `permission_metadata/0`, `admin_tabs/0`, `settings_tabs/0`,
  `route_module/0`, `css_sources/0`, `children/0`. Discovered at
  startup via the `@phoenix_kit_module` beam attribute — the host app
  needs no router edits.
- **Admin pages** — Overview LiveView at `/admin/crm`, Companies
  subtab at `/admin/crm/companies` (gated by `crm_companies_enabled`),
  per-role user listings at `/admin/crm/role/:role_uuid`, and the
  settings page at `/admin/settings/crm`. All use
  `use PhoenixKitWeb, :live_view` so they render inside the admin
  layout with the standard core components (`<.icon>`, `<.button>`,
  `TableDefault`, …).
- **Role opt-in flow** — `PhoenixKitCRM.RoleSettings` context
  (`list_enabled/0`, `list_eligible_roles/0`, `set_enabled/2`,
  `enabled?/1`) backed by `phoenix_kit_crm_role_settings`
  (`role_uuid` PK, FK to `phoenix_kit_user_roles`). System roles
  (Owner, Admin) are excluded from the eligible set; the rest can be
  toggled per role from the CRM settings page.
- **Per-user, per-scope view configuration** —
  `PhoenixKitCRM.UserRoleView` context backed by
  `phoenix_kit_crm_user_role_view` (`(user_uuid, scope)` unique;
  JSONB `view_config`; UUIDv7 PK). Scope is
  `:companies | {:role, role_uuid}`. `PhoenixKitCRM.ColumnConfig`
  declares available + default columns per scope and validates input.
- **Column-management mixin** —
  `use PhoenixKitCRM.Web.ColumnManagement` injects the seven event
  handlers (`show_column_modal`, `hide_column_modal`, `add_column`,
  `remove_column`, `reorder_selected_columns`,
  `update_table_columns`, `reset_to_defaults`) shared between
  `RoleView` and `CompaniesView`. The reusable
  `PhoenixKitCRM.Web.ColumnModal` function component drives drag-to-
  reorder selected columns + click-to-add available columns; UX
  matches the `PhoenixKit.Users` table column picker.
- **Companies subtab placeholder** — `CompaniesView` renders the
  table/card view with column picker and a "schema in development"
  banner. The legal-entity schema lands in a future release.
- **Runtime sidebar bootstrap** —
  `PhoenixKitCRM.SidebarBootstrap` (one-shot `Task` via
  `children/0`, `restart: :temporary`) registers per-role tabs into
  `PhoenixKit.Dashboard.Registry` under the `:phoenix_kit_crm_roles`
  namespace. Re-run from `PhoenixKitCRM.refresh_sidebar/0` after each
  `RoleSettings.set_enabled/2` call. No watcher GenServer.
- **Route module** — `PhoenixKitCRM.Routes` declares the
  parameterized `live "/admin/crm/role/:role_uuid"` route that
  resolves the runtime-registered role tabs. Defines
  `admin_routes/0` and `admin_locale_routes/0` with unique `:as`
  aliases; spliced into `phoenix_kit`'s `live_session
  :phoenix_kit_admin`.
- **`PhoenixKitCRM.Paths`** — centralized URL helpers (`index/0`,
  `companies/0`, `role/1`, `settings/0`) routed through
  `PhoenixKit.Utils.Routes.path/1` for prefix/locale handling.
- **Settings keys** — `crm_enabled` (module on/off, also reflected
  on the admin Modules page), `crm_companies_enabled` (Companies
  subtab visibility).
- **Test infrastructure** — `PhoenixKitCRM.Test.Repo`,
  `PhoenixKitCRM.DataCase` (auto-tags `:integration`, sandbox
  setup), `test_helper.exs` (db-availability check via `psql -lqt`,
  `uuid_generate_v7()` SQL function setup, ExUnit start). Integration
  tests are auto-excluded when the test DB is absent.
- **Tests** — 33 in total: behaviour and tab-shape tests
  (`phoenix_kit_crm_test.exs`), pure-function tests for
  `ColumnConfig` (`available_columns`, `default_columns`,
  `validate_columns`, `get_column_metadata`, cross-scope rejection)
  and `UserRoleView` (`scope_to_string`, `scope_from_string`
  including the malformed-input fallback path, the round-trip
  property, `default_config`).
- **`mix test.setup` / `mix test.reset`** aliases and `cli/0`
  `preferred_envs` so the alias auto-runs in `:test`. `:lazy_html`
  test-only dep for `Phoenix.LiveViewTest`.
- **Documentation** — `README.md` covers features, install, routes,
  database, settings keys, and dev workflow. `AGENTS.md` is the
  AI-agents guide modeled on `phoenix_kit_hello_world` and
  `phoenix_kit_staff` — covers the actual scaffold, runtime sidebar
  bootstrap pattern + known limitation, per-user column config,
  conventions, route-module + tab hybrid, test infrastructure, and
  versioning. PR review template + first review at
  `dev_docs/pull_requests/2026/1-add-crm-module/`.

### Notes

- Migrations for `phoenix_kit_crm_role_settings` and
  `phoenix_kit_crm_user_role_view` live in `phoenix_kit` core (V105),
  not in this repo. The parent app applies them via
  `mix phoenix_kit.install` / `mix phoenix_kit.update`.
- `enabled?/0` rescues errors and returns `false` so the module
  degrades gracefully when the DB isn't available (boot race,
  migration in progress).
- `refresh_sidebar/0` logs `Logger.warning` on Registry errors instead
  of silently rescuing — Registry API drift surfaces in logs rather
  than leaving stale role tabs.
- `UserRoleView.scope_from_string/1` falls back to `:companies` and
  logs a warning on malformed input — defends against data corruption
  causing render-time crashes.
