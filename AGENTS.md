# AGENTS.md

Guidance for AI agents working on `phoenix_kit_crm`.

## Overview

An interaction-tracking CRM built on two primary entities — **contacts**
(people) and **companies** (legal entities) — with the **interactions** logged
between them. Around those sit party roles (supplier / customer / manufacturer
/ partner, plus any a host or admin defines), mailing lists with CSV import, a duplicate/overlap comparison
report, an optional CRM↔user mirror, and per-user column configuration. Each
contact and company carries media (Files/Images, when core Storage is on),
comments (when `phoenix_kit_comments` is enabled), and an Events activity feed.
It implements the `PhoenixKit.Module` behaviour, so a host application
discovers it by adding the package to `deps` — no other config. The one optional key:
`config :phoenix_kit_crm, orders_bridge: MyApp.CRMBridge` turns on the contact
Orders tab (a module exporting `orders_for_contact/1`, returning maps with
`:number`, `:path`, `:inserted_at`); unset, the tab is hidden.

- **Depends on:** `phoenix_kit` `>= 3.15.0 and < 4.0.0` (Hex — 3.15.0 is
  the core this release is verified against; it carries `PhoenixKitWeb.Actor`,
  `Activity.log/3`, `ResourceFolders`, `PhoenixKitWeb.Attachments`,
  `Users.ViewPrefs`, the Settings overview that reads the settings tab's
  `metadata`, `PhoenixKitWeb.PageHeading`, and
  `PhoenixKit.Migrations.ModuleChain`; the compound form keeps the ceiling open across every core
  3.x), `phoenix_kit_comments` `~> 0.5` (hard — the contact and company
  profiles `use PhoenixKitComments.Embed` at compile time, so the dep cannot
  be optional; the Comments *tab* is still
  runtime-gated on `PhoenixKitComments.enabled?/0`). Also `phoenix_live_view`
  `~> 1.1`, `ecto_sql` `~> 3.13`, `gettext` `~> 1.0`, `nimble_csv` `~> 1.2`
  (list import), `rustler` (optional, mirroring core's own declaration for
  `mdex_native`), `lazy_html` (test only, for `Phoenix.LiveViewTest`).
  `phoenix_kit_staff` is deliberately **not** a dep: `PhoenixKitCRM.StaffLink`
  reaches it through `Code.ensure_loaded?/1` + `function_exported?/3` and
  degrades to empty results when it is absent or disabled.
- **Consumed by:** `phoenix_kit_projects` (its extension registry discovers
  `phoenix_kit_project_extensions/0` by name — duck-typed, one-way, no
  dependency in either direction) and `phoenix_kit_comments` (calls
  `resolve_comment_resources/1` and `moderatable_resources/2` on the handlers
  `resource_links/0` names). Keep those callbacks and the
  `RoleSettings` / `ColumnConfig` surface stable; siblings may start
  consuming them.
- **Admin surface:** one `CRM` tab at `/admin/crm` with subtabs Overview
  (`/admin/crm`), Contacts (`/admin/crm/contacts`), Companies
  (`/admin/crm/companies`), Lists (`/admin/crm/lists`), Compare
  (`/admin/crm/comparison`) and Organizations (`/admin/crm/organizations`,
  visible only while core's `enable_organization_accounts` setting is on), plus
  one runtime-registered subtab per opted-in role
  (`/admin/crm/role/:role_uuid`). Settings tab at `/admin/settings/crm`, whose
  Party roles tab (`?tab=party-roles`) manages the role vocabulary; its add / edit
  form is `/admin/settings/crm/party-roles/new` and `/:uuid/edit`.
- **Module key** `"crm"`; settings prefix `crm_`.

## What this module does NOT do

- **No endpoint and no router.** This is a library; the host app provides both,
  and core injects the LiveViews into its own `live_session`.
- **The Overview subtab is not a dashboard.** It is a directory-led front door
  (Companies/Contacts hero cards, a by-role band whose counts deep-link the
  pre-filtered index, a conditional needs-attention row, the newest
  interactions, a Lists row). Dashboards belong to `phoenix_kit_dashboards`.
- **No `Errors` dispatcher.** Context functions return changesets or simple
  `{:error, atom}` shapes handled at the call site; there is no
  atom-to-gettext error module and none is needed yet.
- **No module-owned media table.** Attachments are folder-scoped core
  `PhoenixKit.Modules.Storage` resources (`PhoenixKitCRM.Attachments`), the
  same convention `phoenix_kit_staff` and `phoenix_kit_catalogue` use.
- **No tenant partitioning on PubSub topics.** Topics are global; the
  per-contact and per-company topics are keyed by uuid, so a subscriber must
  already know the record, which bounds fan-out. This is a framework-wide gap,
  not a CRM one.
- **No XLSX list import.** `xlsxir` was evaluated and rejected (unmaintained);
  import is CSV/plaintext only.
- **No destructive migrations.** `down/1` unstamps the version marker and
  drops nothing — pinned by a test that asserts no emitted statement matches
  `DROP` or `TRUNCATE`.

## Commands

```bash
mix deps.get
createdb phoenix_kit_crm_test          # once; DB-backed tests are tagged :integration and auto-skip without it
mix test
mix precommit                # compile --warnings-as-errors + format + credo --strict + dialyzer; run before every commit
```

`phoenix_kit*` deps resolve from Hex. To run against a local checkout, export
`<APP>_PATH` (the dep's app name upper-cased plus `_PATH`); `pk_dep/3` in
`mix.exs` swaps the Hex pin for a `path:` dep at resolve time. Unset means the
Hex pin, so `mix hex.publish` is unaffected. Run `mix deps.get` with the var
exported before the first `mix test` (a stale lock aborts on the optional
`igniter` dep), and never commit a hand-edited `path:` tuple.

```bash
PHOENIX_KIT_PATH=../phoenix_kit mix deps.get && PHOENIX_KIT_PATH=../phoenix_kit mix test
PHOENIX_KIT_COMMENTS_PATH=../phoenix_kit_comments mix test
```

Repo-specific aliases: `mix test.setup` (`ecto.create` + `ecto.migrate` on
`PhoenixKitCRM.Test.Repo`), `mix test.reset` (drop, then `test.setup`),
`mix quality` / `mix quality.ci`. `mix precommit` here also runs
`deps.unlock --check-unused` and `mix hex.audit`.

## Conventions

- **Module key** is lowercase with underscores (`"crm"`) and is used for every
  permission lookup. **Tab ids** are prefixed `:admin_` (`:admin_crm`,
  `:admin_crm_companies`, `:admin_settings_crm`). **URL segments use hyphens,
  never underscores** — the behaviour test enforces it.
- **Never hardcode `/admin/crm/...`.** Navigation goes through
  `PhoenixKitCRM.Paths`, which is itself built on
  `PhoenixKit.Utils.Routes.path/1` for prefix and locale handling. The
  `*_raw/1` helpers return prefix-less paths and exist only for consumers that
  apply their own prefix (the comments back-link resolver).
- **Routing — two patterns coexist, never on the same path.** Tabs carrying
  `live_view:` generate their own routes (the list/index pages and settings);
  `PhoenixKitCRM.Routes` hand-declares only *parameterized and detail* routes
  (`/role/:role_uuid`, `new`, `:uuid`, `:uuid/edit`, list members/import,
  `/admin/settings/crm/party-roles/new` and `:uuid/edit`),
  because dynamic tabs registered into the Dashboard Registry at runtime do not
  trigger router compilation. Declaring one path in both places compiles the
  host router with "this clause cannot match…", which breaks any host running
  `--warnings-as-errors`; a test pins the disjointness. `admin_routes/0` and
  `admin_locale_routes/0` must both exist, cover the same paths, and use unique
  `:as` aliases (`crm_role_view` / `crm_role_view_locale`); their quoted blocks
  are spliced inside `live_session :phoenix_kit_admin`, so they may contain
  `live` declarations and nothing else. Never hand-register CRM routes in a
  host router — routes outside that live_session lose the admin layout and
  crash on cross-page navigation.
- **LiveViews use `use PhoenixKitWeb, :live_view`** (all 17 of them). That
  imports core's components (`<.icon>`, `<.button>`, `<.input>`,
  `TableDefault`, …), gettext and the admin layout. Do not switch to
  `use Phoenix.LiveView`, and do not wrap templates in `LayoutWrapper` — admin
  LiveViews never do. Assigns available in admin pages:
  `@phoenix_kit_current_scope`, `@phoenix_kit_current_user`, `@current_locale`,
  `@url_path`.
- **An edit page is named by its record** (`Web.EditHeader.assign_edit/4`,
  called from `handle_params/3` — core clears `page_heading` on every later
  `handle_params`): the header shows the name, linked to the record's page,
  the tab reads "Edit <name>", and the trail stops at the list. The titles
  come from core's `PhoenixKitWeb.PageHeading.assign_edit/3` (core's wording
  and translations); the helper picks the first non-blank name candidate and
  assigns the crumbs. A record with no page of its own (a party role) passes
  no path, so its heading is plain text.
- **Gettext:** own backend `PhoenixKitCRM.Gettext` over `priv/gettext`
  (en, et, ru, uk). Modules add `use Gettext, backend: PhoenixKitCRM.Gettext`
  *after* the LiveView macro. Every tab carries
  `gettext_backend: PhoenixKitCRM.Gettext` (a test asserts it). Refresh with
  `mix gettext.extract` then `mix gettext.merge priv/gettext`. `uk` must carry
  every msgid of `default.pot` (`uk_locale_test.exs`), so a new string needs
  its Ukrainian text in the same change. Two groups of
  msgids in `priv/gettext/default.pot` are **hand-maintained** because the
  extractor cannot see them: tab labels (plain strings in `Tab.new!(label:)`)
  and column labels (module-attribute literals in `column_config.ex` resolved
  at runtime via `Gettext.gettext(backend, label)`). The `elixir-autogen` flag
  is stripped from the `"CRM"`, `"Organizations"` and `"Organization"`
  anchors so they survive the removal of their macro call sites — a re-run of
  `mix gettext.extract` re-adds the flag and line refs, so strip them again
  (`i18n_test.exs` fails until you do).
- **JS hooks ship as a prebuilt bundle**, `priv/static/assets/phoenix_kit_crm.js`,
  declared by `js_sources/0` under the namespaced global `PhoenixKitCRMHooks`
  with `scope: :admin`: core's `:phoenix_kit_js_sources` compiler puts it in
  the admin bundle, which public pages never download, behind a stub per name
  in `hooks:`. A new hook goes in that list (a test reads the file against it)
  and must be a plain object of callbacks; one that must see the very first
  `push_event` cannot stand behind a stub. Never register a hook from an
  inline `<script>` — morphdom does not execute inserted script tags, so the
  hook vanishes on LiveView navigation.
- **`css_sources/0` returns `[:phoenix_kit_crm]`.** Tailwind source discovery is
  automatic — core's `:phoenix_kit_css_sources` compiler scans this module's
  templates and writes the host's `assets/css/_phoenix_kit_sources.css`.
- **`enabled?/0` rescues and returns `false`** so the module degrades gracefully
  when the DB is not reachable (during boot, for instance).
- **Activity logging:** mutations log `"crm.<verb>"` actions through
  `PhoenixKitCRM.Activity`, a thin wrapper over core's never-raising
  `PhoenixKit.Activity.log/3`; the actor comes from `PhoenixKitWeb.Actor`
  (scope first, then the bare current user). The Events-tab labels live in
  `PhoenixKitCRM.ActivityLabels`. Never put PII (email, phone, free-text body)
  in activity metadata, and never set `target_uuid` to a non-user — it drives
  core notifications.
- **Party roles are data (V10).** The vocabulary is
  `phoenix_kit_crm_party_role_types`, managed through
  `PhoenixKitCRM.PartyRoleTypes` — nothing iterates a hard-coded role list
  any more (`PartyRole.roles/0` is the ACTIVE keys; `builtin_roles/0` is the
  seeded four). `grant_role/4` accepts only an ACTIVE key (unknown or archived
  → changeset error on `:role`); a party that already holds a role keeps it
  when the type is archived, and every lookup, badge, tab and count still
  works for it. Built-ins can be relabelled, never archived or deleted (the
  catalogue grants `supplier` / `manufacturer` by key); a custom type nobody
  ever held can be deleted, otherwise only archived (the FK is RESTRICT, and a
  revoked row still counts). A key is immutable and cannot be an index filter
  id (`all active inactive trashed`). A host creates its roles idempotently
  with `PartyRoleTypes.ensure/3`, which never overwrites an admin's edit. The
  admin manages them in Settings → CRM → Party roles (`SettingsLive` list:
  drag to reorder via core's `sortable_tbody`, archive / restore / delete;
  `PartyRoleFormLive`: translated name and description through core's
  `MultilangForm` — stored as `"_name"` / `"_description"` in `data`, the
  `_title` convention — plus badge and icon from short lists). The key is derived
  from the primary-language name on create (`PartyRoleTypes.derive_key/1`;
  a name with no Latin letters needs one typed) and is read-only afterwards.
  Pages load `PartyRoleTypes.types_by_key/0` ONCE and pass the map to
  `PartyRoleHelpers.role_label/2,3` / `role_badge_class/2` — never a query per
  badge. Names: the viewer's language → the primary language → (built-in)
  gettext → the key. Tabs and overview cards name a SET, so a built-in uses
  its gettext plural (until an admin renames it) and a custom role its plain
  name — plurals cannot be derived from one field in ru/et. The forms offer
  the active types plus any archived one the party still holds (so it can be
  unticked); `sync_roles/3` only reconciles those. `up/1` replays every
  version, so V04's `role_check` is guarded on the types table not existing —
  without that, a replay would re-add the CHECK and reject custom roles.
- **Soft delete** is a `status` string column with the sentinel `"trashed"` and
  the prior status stashed in `metadata`; the changeset logic is shared through
  `PhoenixKitCRM.SoftDelete`. Every listing query filters it.
- **Interaction anchor:** every interaction anchors to exactly one record,
  `contact_uuid` XOR `company_uuid` (both hard FKs, DB CHECK
  `num_nonnulls(...) = 1`). "Anchor" is the deliberate word — `subject` is the
  title. The anchor is IMMUTABLE after create (`update_changeset/2` never casts
  it) and composers stamp it server-side.
- **A meeting on a project (V8):** an interaction may carry `project_uuid`
  (a SOFT reference to `phoenix_kit_projects` — no FK, the projects module
  is optional and released on its own) and `duration_minutes`. The projects
  hub's Client tab (`Web.ProjectClientLive`) hosts `InteractionsComponent`
  in **project mode**: the feed is `Interactions.list_for_project/2`, the
  composer takes a duration, billable, and minutes per attendee from our
  side (staff people and "me"), and each attendee's minutes become an entry
  in the project's work ledger through `ProjectsLink` (`apply/3` behind
  `function_exported?/3`, exactly like `StaffLink`; actor = the attendee,
  `metadata.entered_by_uuid` = the author, `metadata.interaction_uuid`).
  The CRM never reads the ledger back: a row shows its own length, not the
  time logged. Per-attendee minutes default to the duration; a client
  contact or a free-text party is an attendee, never time.
- **A project's interactions on the projects API** (`ProjectApi`, the
  `api:` of the Client extension — `PhoenixKitProjects.Extensions.ApiProvider`
  by name, the projects module is not a dependency): `/ext/interactions`
  list / get / create / update with type, subject, body, occurred_at,
  time_zone, duration_minutes, parties (a replace list; each name resolves
  to a contact or a staff person that must exist) and `event_uuid`. The
  anchor is always the project's client company (read through
  `PhoenixKitProjects.Extensions.config/2` by name; none → 409 `no_client`).
  Time is never logged here — the projects API's own `/time` is.
- **An interaction has a status (V9):** `planned` | `happened` |
  `cancelled` (`Interaction.statuses/0`; every row before V9 is
  `happened`). A plan is THE SAME ROW the record will be: "Log what
  happened" / "It was cancelled" change its status, never write a second
  row. While planned, `occurred_at` is when it is meant to start and
  `planned_at` follows it; once logged, `occurred_at` is the real start and
  `planned_at` keeps what was agreed (the row's "Planned 14:00" badge when
  the two differ). `location` is where. Nothing flips a plan by the clock:
  one past its time is `Interaction.overdue?/2` ("needs an outcome") until
  a person says. A cancelled one keeps its note and its length ("drove two
  hours, the client cancelled at the door"), and in a project its time
  goes to the ledger like any other; a plan logs no time at all
  (`log_attendee_time/2` is a no-op for it, and one with ledger entries
  cannot be made a plan again). `happened` with a start more than five
  minutes ahead is refused, in the composer and on the API.
- **Every reader of interactions must say what it means by one.** The
  table used to hold only what happened: `list_recent/1` and
  `count_interactions/0` now leave plans out, `list_planned/1` is the
  plan across the CRM (the overview's "Planned"), the feeds
  (`list_involving/2`, `list_for_company/2`, `list_for_project/2`) return
  everything and the component splits it (`planned_rows/1` /
  `feed_rows/1`); the component reads the newest 100 records
  (`:limit` 101, a note when more exist) and every plan, uncut. The note's
  "Show older" adds 100 (`feed_size`); a refresh of the same feed keeps
  the size, another anchor, scope or project starts at 100 again. A new
  query that forgets the status will show a future meeting as the
  client's last contact.
- **One layout on every page:** the feed with a "Planned" card on the
  page, the composer in a drawer the host LiveView owns
  (`Web.InteractionsDrawer`: `init/2`, `open/2`, `handle_info/3`,
  `<.drawer>`; core's drawer sends its close event to the view, so a
  LiveComponent cannot own one). Contact page, company page and the
  projects hub's Client tab all mount `InteractionsComponent` twice — the
  feed (`show_composer={false}`) and, per open, a fresh composer instance
  (`show_feed={false}`, `open_editing_uuid`, `open_status`). The feed asks
  for the drawer by message (`{:crm_client, :compose, opts}`), the
  composer answers `{:crm_client, :saved | :cancel}`. A LiveView test
  opens it first (`live_composer/2` in `LiveCase`).
- **The activity trail is the row's history** (one mutable row needs one):
  `crm.interaction_planned`, `crm.interaction_moved` (`moved_from`),
  `crm.interaction_cancelled`, `crm.interaction_logged` — each with
  `status` and, on a change, `status_from`.
- **Who is told** (`InteractionNotifier`): the users behind a plan's
  parties (a staff person's or a contact's `user_uuid`, read live and
  schemaless; free text reaches nobody) when they are added to a plan,
  when it moves and when it is cancelled — the ONE activity entry fanned
  out through core's `Notifications.fan_out_from_activity/2`. No reminder before the start yet: that
  needs a scheduled job.
- **Interactions on other modules' calendars** (`CalendarItems`): read-only
  maps, asked for on every load and never copied. `for_project/3` is the
  Client extension's `calendar:` (the projects hub's Calendar tab;
  `ProjectsLink.calendar_changed/1`, called from the project-feed
  broadcast, has open tabs read again), `for_user/3` is
  `phoenix_kit_calendar_sources/0` (a person's own calendar: what they
  wrote, or are a party to through their contact or staff record — the
  list IS the permission check). Both modules are reached by name only.
- **The client on the projects list** (`ProjectColumns.for_projects/1`,
  the Client extension's `project_columns:`): the projects module hands
  over a whole page of project uuids and gets `[%{key: "client", label,
  values: %{project_uuid => %{text, url}}}]` back — the Client rows'
  `config["company_uuid"]` (the projects module's enablement table, read
  schemaless) then the companies, a fixed number of reads however many
  projects. Trashed and missing companies have no value; an install
  without the projects module answers the bare column. The company path is
  built once and the uuid substituted, because `Paths.company/1` resolves
  the URL prefix on every call.
- **Project calendar events are no longer the plan.** Before V9 "Plan
  ahead" made a project event and the record pointed at it
  (`metadata.event_uuid`). Rows that still carry the pointer keep their
  "Planned …" badge; nothing new writes it, and an unlogged calendar event
  is no longer listed as a meeting to log (a milestone is not one).
- **Interactions are mentionable** (`InteractionLinks`, type
  `crm_interaction`, declared in `resource_links/0` with contacts and
  companies): a task whose description carries
  `#[crm_interaction:<uuid>|<label>]` is listed on the meeting through
  core's reverse index (`PhoenixKit.Mentions.list_backlinks/3`) — no join
  table. The chip's link lands on the anchor's page, interactions tab. One
  permission gates search and visibility: CRM module access, nothing per
  record. The hub hands the tab `host_paths["new_task"]`; "Add task" on a
  row opens it with the chip pre-filled.
- **PubSub:** the module's own topics live on core's internal manager
  (`PhoenixKitCRM.PubSub.subscribe/1`, messages `{:crm, event, payload}`).
  Broadcasts are best-effort, rescued, and sent **after** the DB commit — a
  saved record must never be reported as failed because a broadcast hiccuped.
- **Schemas:** UUIDv7 primary keys, and every table-backed schema must
  `use PhoenixKit.SchemaPrefix` so its queries target the schema core's
  migrations installed into (a conformance test scans `lib/**/*.ex` for it).
  Free-text search terms go through `PhoenixKitCRM.Search` for LIKE/ILIKE
  escaping.
- **Index filter strips** (Contacts and Companies share the rules): the default
  tab is **All** (everything not trashed); the Active/Inactive pair appears only
  once inactive records exist; role and status tabs render only when they have
  results or are the active tab; every label carries a search-independent count;
  a tab click resets search.

### Landmines

- **Cross-module PubSub server mismatch.** Sibling modules broadcast on the
  HOST app's PubSub via `PhoenixKit.PubSubHelper`; `PubSub.subscribe/1`
  subscribes on core's *internal* manager and hears none of it. Use
  `PubSub.subscribe_host/1` (and `unsubscribe_host/1`) for any cross-module
  topic, such as the catalogue's.
- **Inner-joining `contact` on interactions silently drops company-anchored
  rows.** The feeds LEFT JOIN both anchors with a per-anchor trashed guard;
  any new interaction query must do the same.
- **`phoenix_kit_crm_role_settings` has no `id`/`uuid` column** — its primary
  key is `role_uuid` (`@primary_key {:role_uuid, :binary_id, autogenerate:
  false}`). Queries that assume the usual key shape fail at runtime.
- **`project_uuid` on an interaction has no FK.** A deleted project leaves
  its interactions pointing at nothing; the Client tab is gone with the
  project, the rows stay the company's. Do not add a cascade here — the
  projects module is optional.
- **Runtime role subtabs can vanish.** They live in the runtime-only
  `:phoenix_kit_crm_roles` namespace, which
  `PhoenixKit.Dashboard.Registry.load_admin_defaults/0` wipes if it is called
  at runtime. They reappear on the next `RoleSettings.set_enabled/2` or an
  application restart — an accepted trade-off for not running a persistent
  watcher GenServer.

## Content-Security-Policy

The module works under a host policy that allows inline code by nonce only
(`script-src 'self' 'nonce-…'`; core's `guides/content-security-policy.md`).
Its own markup has no inline `<script>` / `<style>` and no inline event
handler. `test/csp_inline_tags_test.exs` scans the module's templates and
registered bundles for common violations. Browser enforcement depends on the
host's response headers and nonce propagation. Core's `PhoenixKitWeb.CSP`
came with 3.10.0, below this module's floor, so it is called directly: there
is no feature-detecting `PhoenixKitCRM.Web.CSP` wrapper, and none is needed.

- **Bundle** (`priv/static/assets/phoenix_kit_crm.js`): creates no
  `<style>` / `<script>`, evaluates no strings. `CrmWhenWarnings` builds its
  warning lines with `innerHTML` from escaped text only (`esc/1`).
- **Nested LiveView:** the projects hub embeds `Web.ProjectClientLive` with
  `live_render`. It has `use PhoenixKitWeb, :live_view`, which carries
  `on_mount PhoenixKitWeb.CSP`; the embedding page passes the nonces in the
  session (`nested_session`). Keep both halves.
- **Adding an inline tag:** write `nonce={PhoenixKitWeb.CSP.nonce(:style)}`
  on `<style>`, or `:script` on `<script>` — in a `~H` template, where the
  lint accepts exactly that expression for the tag's own kind. For event
  handlers, use a `phx-` binding or a hook in the bundle.

## Architecture

```
lib/phoenix_kit_crm.ex                       # PhoenixKit.Module behaviour: tabs, route/migration
                                             # modules, css/js sources, project extension,
                                             # comment-resource resolver, refresh_sidebar/0
lib/phoenix_kit_crm/
├── paths.ex / routes.ex                     # URL helpers; parameterized admin routes
├── contacts.ex / companies.ex               # Contexts: CRUD, soft-delete, search, mirror writes
├── interactions.ex                          # Context: interactions + involved parties
├── interaction_links.ex                     # `crm_interaction` for core's Mentions/ResourceLinks
├── projects_link.ex                         # Soft (apply/3) reads of events, writes into the ledger
├── project_api.ex                           # `/ext/interactions` for the projects JSON API
├── project_columns.ex                       # The Client column on the projects list
├── party_roles.ex                           # grant/revoke/query a role on a party
├── party_role_types.ex                      # The role vocabulary as data (V10): built-ins + admin/host-defined
├── lists.ex + lists/{import,import_report}.ex  # Contact lists, CSV/plaintext import engine
├── schemas/                                 # Contact, Company, CompanyMembership, Interaction,
│                                            # InteractionParty, PartyRole, ContactList, ListMember
├── role_setting.ex / role_settings.ex       # Which roles get a CRM role page (not access)
├── column_config.ex                    # Column catalog per scope + its TableColumns spec
├── migrations.ex                            # Module-owned versioned chain
├── soft_delete.ex / search.ex / pub_sub.ex  # Shared helpers
├── activity.ex / activity_labels.ex         # Activity wrapper + Events-tab labels
├── mirror.ex                                # Pure diff/resolve engine for the CRM↔user mirror
├── attachments.ex                           # Core Storage folders for a contact/company
├── staff_link.ex                            # Guarded, optional phoenix_kit_staff integration
├── catalogue_import.ex                      # Engine behind the catalogue→CRM backfill tasks
├── gettext.ex / sidebar_bootstrap.ex
└── web/
    ├── crm_live.ex                          # Overview (directory front door)
    ├── contacts_live.ex / contact_form_live.ex / contact_show_live.ex
    ├── companies_live.ex / company_form_live.ex / company_show_live.ex
    ├── lists_live.ex / list_form_live.ex / list_members_live.ex / list_import_live.ex
    ├── comparison_live.ex                   # Duplicate-email + list-overlap report
    ├── organizations_view.ex / role_view.ex / settings_live.ex  # settings: General, Role Access, Party roles
    ├── party_role_form_live.ex              # Add / edit a party role (MultilangForm)
    ├── project_client_live.ex               # The Client tab contributed to phoenix_kit_projects
    ├── interactions_component.ex            # Dual-anchor composer + feed (contact AND company)
    ├── events_component.ex / media_component.ex
    ├── components/{mirror_panel,mirror_conflict_modal,tab_intro}.ex
    ├── column_management.ex
    ├── edit_header.ex                       # An edit page's header, named by its record
    └── cell_format.ex / interaction_helpers.ex / party_role_helpers.ex
lib/mix/tasks/                               # One-time backfills: import suppliers / manufacturers
                                             # from the catalogue; rename the legacy client role
```

**Profiles.** `ContactShowLive` opens a contact with Interactions / Files /
Images / Comments / Events tabs. `CompanyShowLive` adds a Members roster and an
Interactions tab that both logs company-anchored interactions and merges its
members' own behind an All | Company | People filter; Edit rides the layout's
`page_action` chip, and the identity block (logo, status, role badges) opens the
Overview tab.

**Mirror.** A `Company` mirrors an `account_type: "organization"` user and a
`Contact` an `account_type: "person"` user. `PhoenixKitCRM.Mirror` is pure —
field maps, a per-field divergence diff, and a resolver; it never touches the
DB, and the `Companies` / `Contacts` contexts own every write. Its rules:
master is the side the form you are on transfers *from*; two non-blank,
genuinely different values are a **conflict** the caller must surface (the
conflict modal), never silently overwrite, while one blank side is just a fill;
values compare trimmed. `diff/2` and `resolve/4` key on the **CRM-side symbolic
atom** (`:name`, `:email`) for both kinds, never a raw `User` column — a
contact's `name` splits across `first_name`/`last_name`, so a diff entry must
never be fed straight into `put_change/3`. **The CRM never writes a real
account's name or email** — the email is that person's login. Only a CRM
placeholder (`Mirror.placeholder_user?/1`: unconfirmed, `custom_fields.source`
`crm_contact` / `crm_company`, the rule `phoenix_kit_staff` applies to its own)
is written by a resolution or a blank-fill; for any other account the
contexts drop the user-side deltas, the CRM keeps its own value, the link is
still made, and the conflict modal (`account_locked`) and the flash say so.

**Managed mirrors.** `ManagedMirror` offers the explicit creation option through
core's managed-organization API, which every core since 3.5.0 ships (the
floor is 3.15.0). The signed-session actor and required first manager go to
core's authorized lifecycle; a bare Scope/User or an email match grants no access. The company row
is locked and re-read before creation to avoid orphaning a concurrent mirror.
`Mirror.field_map/2` maps managed company email to `contact_email`; comparisons,
resolution and reverse adoption must never copy its `.invalid` login placeholder.
Claimed managed profiles stay read-only under `AccountGuard`, just like other
claimed accounts. An added account in a session stack stands on its own
authority in core's `ManagedOrganizations.Actor` (2026-11-09); only an
organization slot borrows from the account it was entered from.

**Tab registration.** Static tabs come from `admin_tabs/0` and
`settings_tabs/0`. Per-role tabs are registered at runtime by
`PhoenixKitCRM.SidebarBootstrap` into `PhoenixKit.Dashboard.Registry` under
`:phoenix_kit_crm_roles`, in three places: at boot via `children/0` as a one-shot
`Task` (`restart: :temporary`), and after every `RoleSettings.set_enabled/2` and
every `enable_system/0` (the boot run is a no-op while the module is off), both
via `PhoenixKitCRM.refresh_sidebar/0` (which unregisters, then re-bootstraps).

**Per-user column configuration.** `PhoenixKitCRM.ColumnConfig` defines
available columns and defaults per scope: `:organizations`, and
`{:role, role_uuid}` (mirroring the standard PhoenixKit user fields — email,
username, full_name, status, registered, last_confirmed, location). Each
admin's choice is core's (`PhoenixKitWeb.TableColumns` over
`PhoenixKit.Users.ViewPrefs`), under `ColumnConfig.view_key/1`
(`crm.organizations`, `crm.role.<uuid>`); the company page's catalogue-items
columns under `crm.company.catalogue_items`. The picker is core's live
`column_settings_modal/1`, wired into LiveViews with
`use PhoenixKitCRM.Web.ColumnManagement`. `phoenix_kit_crm_user_role_view`
is no longer read — V7 copied its lists into core once.

**PubSub topics** (all via `PhoenixKitCRM.PubSub`):

| Topic | Carries |
|---|---|
| `crm:contact:<uuid>:interactions` | One contact's feed — as interaction subject or resolved party |
| `crm:company:<uuid>:interactions` | One company's feed — company-**anchored** interactions only |
| `crm:project:<uuid>:interactions` | One project's feed — either anchor, including former clients |
| `crm:company:<uuid>` | One company's page: member roster joins/leaves/renames |
| `crm:lists` | Contact-list membership changes and counters (an import sends one `:members_imported` per committed chunk, not `:member_added` per row) |

Interaction messages are `{:crm, event, %{interaction_uuid: uuid}}` with `event`
one of `:interaction_created | :interaction_updated | :interaction_deleted`;
roster messages are `{:crm, event, %{contact_uuid: uuid}}` with `:member_joined
| :member_left | :member_changed`. A company's soft-delete flip sends
`{:crm, :company_visibility_changed, %{company_uuid: uuid}}` to each affected
party contact's feed. Anchor trash/restore also refreshes affected project feeds.
The Client tab subscribes to calendar updates through `ProjectsLink.subscribe_events/1`,
which uses the projects module's own PubSub contract.

**Settings.** `crm_enabled` (module on/off, via `enable_system/0` /
`disable_system/0`) and the one-time flag `crm_settings_backfilled` are the
keys this module owns. It reads core's
`enable_organization_accounts` to decide whether the Organizations subtab is
visible, and core's `time_zone` for interaction timestamps. The settings tab's
`metadata` (a description, keywords, and one `search` group per `?tab=` id of
`SettingsLive`) is what core's Settings overview lists and searches; a tab
added to the page gets a group there, and `i18n_test.exs` drives it through
core's `Sections` so a missing translation fails.

**Permission.** The base key `"crm"` (label "CRM", icon `hero-users`) reaches
the records and is carried by every record tab. One sub-key, `"crm.settings"`
(`PhoenixKitCRM.settings_permission/0`, checked by `can_change_settings?/1`
as the sub-key AND the base held — not `Scope.can?/2`, which also needs the
module enabled; in a host, core's admin mount gate still refuses a disabled
module's pages, so re-enabling is core's Modules page), gates the settings page (module switch, role
access, party roles), the party-role form and the role pages — a role page
lists every holder of the role with their email. Each of those LiveViews
refuses at `mount/3` and re-checks in every write event (the role page on every
param change too, so a live patch to another role's uuid passes the same gate); the settings tab and
the role subtabs carry the sub-key too. Only a non-system role can be given a
role page (`RoleSettings.set_enabled/3` answers `{:error, :not_eligible}`, and
the enabled lists ignore a stray system-role row). `migrate_legacy/0` grants
`crm.settings` once to every role that held `crm`, behind the
`crm_settings_backfilled` flag, which is set only when every grant succeeded;
it reads the holders with its own query (a failed read answers `{:error, :lookup_failed}`, flag unset), because core's
`get_permissions_for_role/1` rescues an error to `[]`, which would read as
"nobody holds crm" and set the flag for good.
**No Owner or Admin account is ever offered or linked** (`AccountGuard`): the
"Link existing…" pickers leave them out and `Contacts.link_user/2`,
`Contacts.connect_user/2` and `Companies.connect_user/2` answer
`{:error, :privileged_account}`. The Organizations list leaves them out too.
Mirror profile writes use `AccountGuard.update_placeholder_profile/3`, which
re-reads the user under a row lock and checks its current ownership before
writing; blank fills also re-check that each field is still blank. Never
authorize a profile write from a caller's stale placeholder snapshot.
Other person accounts' names and emails stay
visible to a `crm` holder in the picker — the email is how a contact is
matched to its account, and the CRM is itself a directory of people.
Comment moderation: `moderatable_resources/2` (on `PhoenixKitCRM` for
`crm_contact` / `crm_company`, on `InteractionLinks` for `crm_interaction`)
answers `:all` for a CRM holder while the module is on, else `[]`. The
contributed projects extension declares
`module_key: "crm"` and `permission_actions: [:view]` so a tab re-exporting CRM
data requires the CRM permission, not the viewer's projects permission — and so
the hub derives no write surface from it.

**Cross-module surface.** CRM consumes `PhoenixKit.Users.Roles` (eligible-role
listing excludes the system Owner and Admin roles) and
`PhoenixKit.Users.Auth.User` (referenced by UUID from `companies.user_uuid`),
and core's `PhoenixKit.Users.ViewPrefs` for column choices.

## Database & migrations

Owns a versioned chain: `PhoenixKitCRM.Migrations` via `migration_module/0`,
marker `crm_schema:<N>` as a `COMMENT ON TABLE phoenix_kit_crm_contacts`,
currently **V11**. `mix phoenix_kit.update` applies it in hosts; the test suite
applies it through `PhoenixKitCRM.Test.SchemaMigration` (see Testing).
A marker-less table reads as version 0 — the core-baseline shape from before
the chain existed.

Adoption rules:

- **V01 is adoptive and must never be edited.** It `CREATE TABLE IF NOT EXISTS`
  nine tables core historically created, shape-identical to core's DDL
  (constraint and index names included), and adds the one genuinely new object:
  `phoenix_kit_crm_companies.user_uuid` (nullable FK → `phoenix_kit_users`,
  `ON DELETE SET NULL`) plus its partial unique index. Because V01 changes no
  adopted shape, core's `ExpectedSchema` manifest stays accurate and no core
  release is needed for it.
- **A shape change is V2+ and needs core's ExpectedSchema exclusion first.**
  Core's chain always runs ahead of this one, so adoption's presence-only check
  is safe: by the time V01 runs, every adopted table is already at core's
  current shape.
- **Every statement is idempotent** (`IF NOT EXISTS`, `DO` blocks guarded on
  `pg_constraint`, `COMMENT`), so the chain replays safely. A one-time
  data copy (V07) guards on the `crm_view_prefs_copied_at` settings row it
  writes after copying (and on core's table being present), so a replay
  changes nothing.
  `up_statements/1` returns the SQL as data — the testable single source.
- **`down/1` drops nothing.** It only unstamps or re-stamps the marker.
- **The marker is read, the prefix validated and a constraint guarded through
  core's `PhoenixKit.Migrations.ModuleChain`**, never a private copy. A catalog
  that cannot be read raises there; the old reader answered `0`, which means
  "not installed" and has core write a migration from V1.

Module-owned tables:

- `phoenix_kit_crm_contacts` — people (the primary entity); soft-delete via `status`
- `phoenix_kit_crm_companies` — legal entities; soft-delete via `status`; `user_uuid` is the mirror link
- V11 adds `external_source` (≤ 50) / `external_id` (≤ 255) to both
  `phoenix_kit_crm_companies` and `phoenix_kit_crm_contacts`: a CHECK that an
  id has a source, and a partial unique index `(external_source, external_id)
  WHERE external_id IS NOT NULL` (`idx_crm_companies_external_ref`,
  `idx_crm_contacts_external_ref`) covering trashed rows too. Cast by
  `PhoenixKitCRM.ExternalRef` from both forms; looked up with
  `get_{company,contact}_by_external_ref/2` and the batched
  `map_{companies,contacts}_by_external_ids/2`, which find trashed rows too.
- `phoenix_kit_crm_company_memberships` — contact↔company associations (role / department)
- `phoenix_kit_crm_interactions` — logged interactions, anchored to a contact XOR a company; V8 adds `project_uuid` (soft ref, partial index `idx_crm_interactions_project`) and `duration_minutes`; V9 adds `status` (CHECK `planned|happened|cancelled`, default `happened`), `planned_at`, `location` and the partial index `idx_crm_interactions_planned`
- `phoenix_kit_crm_interaction_parties` — an interaction's involved parties and their frozen snapshots
- `phoenix_kit_crm_party_role_types` — the role vocabulary (V10): `key` (unique, immutable, `[a-z][a-z0-9_]*`, ≤ 30), `badge`, `icon`, multilang `data` (`name` / `description`), `status` `active|archived`, `builtin`, `position`. Four rows are seeded (supplier, manufacturer, customer, partner; positions 10–40, empty `data` so the gettext names stay the default)
- `phoenix_kit_crm_party_roles` — a role from that vocabulary on a company or contact (polymorphic soft ref); `role` is a FK to `party_role_types.key` (`ON DELETE/UPDATE RESTRICT`, replacing the pre-V10 CHECK) and a partial unique index on `(roleable_uuid, role) WHERE is_active` makes a duplicate active role impossible
- `phoenix_kit_crm_lists` / `phoenix_kit_crm_list_members` — mailing lists and members
- `phoenix_kit_crm_role_settings` — primary key `role_uuid` (FK → `phoenix_kit_user_roles`); columns `enabled`, `inserted_at`, `updated_at`
- `phoenix_kit_crm_user_role_view` — UUIDv7 PK; `(user_uuid, scope)` unique; `view_config` is a JSON map. Kept, not read: V7 copied its column lists into core's view preferences; a later version may drop it

All schemas use UUIDv7 primary keys and `use PhoenixKit.SchemaPrefix`.

## Testing

Test DB `phoenix_kit_crm_test` against `PhoenixKitCRM.Test.Repo`; create it once
with `createdb phoenix_kit_crm_test` (or `mix test.setup`). Without a reachable
DB, `:integration`-tagged tests auto-exclude and the unit tests still run — the
behaviour, migration-SQL, mirror, search, path, activity-label and conformance
tests are all DB-free.

`config/test.exs` sets `config :phoenix_kit, repo: PhoenixKitCRM.Test.Repo`;
without it every call through `PhoenixKit.RepoHelper` crashes with "No
repository configured". It also sets `config :phoenix_kit, pubsub:
PhoenixKitCRM.Test.PubSub`, the host server `subscribe_host/1` targets.
PG env vars honoured: `PGUSER`, `PGPASSWORD`, `PGHOST`, `PGPORT`, `PGDATABASE`,
`MIX_TEST_PARTITION`.

`test/test_helper.exs`, in order: refuses to run against a known live database
by name (`LiveDatabaseGuard`); probes for the test DB and starts the repo;
checks the `schema_migrations` ownership marker when `PGDATABASE` is set
(`SchemaOwnerGuard`, so a shared DB owned by another package cannot have this
package's same-numbered migrations silently skipped); creates the `uuid-ossp`
extension and a `uuid_generate_v7()` function; runs core's chain with
`PhoenixKit.Migration.ensure_current/2`; runs the module's own chain through
`Ecto.Migrator` against `PhoenixKitCRM.Test.SchemaMigration`; stamps ownership;
starts `PhoenixKit.PubSub.Manager`, `PhoenixKit.ModuleRegistry`, the rate-limiter
backend and the test Endpoint; forces the URL prefix to `/` (so admin paths
resolve under `/en/admin/crm`, which the test router mounts); and installs a
logger filter that drops the expected `"Failed to query setting …"` sandbox
noise.

`PhoenixKitCRM.Test.SchemaMigration.migrator_version/0` deliberately offsets the
chain version by a large constant: `schema_migrations` on a shared test DB is
one physical table every sibling module writes into, and a bare `{1, Module}`
entry collides with another package's version 1 and is treated as already
applied.

Support modules:

- `test/support/test_repo.ex` — `PhoenixKitCRM.Test.Repo`
- `test/support/data_case.ex` — auto-tags `:integration`, sets up the SQL sandbox
- `test/support/live_case.ex` — LiveView case: wires `Test.Endpoint` and the
  sandbox, provides `fake_scope/1`, `settings_scope/1` (adds `crm.settings`
  and registers the CRM, without which `Scope.can?/2` refuses every sub-key),
  `as_unclaimed!/1` and `put_test_scope/2`, imports `ActivityLogAssertions`
- `test/support/{test_endpoint,test_router,test_layouts,test_hooks}.ex` — a
  `server: false` endpoint plus a router mounting the CRM LiveViews under
  `/en/admin/crm`, minimal layouts, and an `on_mount` hook faking
  scope/current_user from the test session
- `test/support/activity_log_assertions.ex` — `assert_activity_logged/2` and
  `refute_activity_logged/2` (match action plus an actor / resource / metadata
  subset)
- `test/support/{schema_owner_guard,live_database_guard,schema_migration}.ex`

Conditional exclusion beyond `:integration`: `:requires_catalogue` (the
supplier-import tests need `phoenix_kit_cat_suppliers.crm_company_uuid` in the
test DB), and `:needs_unreleased_core` (a feature on core's `main` that the
floor does not have yet; `test_helper.exs` names it, and both go when the floor
moves).

Conformance tests worth knowing about: `core_pin_conformance_test.exs` fails the
build if the `:phoenix_kit` requirement is re-narrowed to a single core minor
(the `~> 3.5.x` trap, which only breaks consumers) or if a local path override
reaches a commit; `schema_prefix_conformance_test.exs` scans `lib/` for a
table-backed schema missing `use PhoenixKit.SchemaPrefix`.

The first user a test registers is the site's first user, whom core makes
Owner and confirms: a test that links a registered account calls
`Test.SiteOwner.ensure!/0` in its setup first (the CRM refuses to link an
Owner), and a fixture standing in for a CRM placeholder goes through
`as_unclaimed!/1`, or `Mirror.placeholder_user?/1` reads it as a real
account.

Known noise: `Phoenix.LiveViewTest` emits `missing_form_id` warnings for forms
rendered without an `id`, and the logger filter above swallows the settings
`OwnershipError` messages background processes produce without a sandbox
connection. Neither is a failure.

The suite touches the SQL sandbox plus spawned settings queries, so vary the
seed when checking stability:

```bash
for s in 0 1 2 3 17 42 99 999; do mix test --seed $s; done
```

## Feature notes

Feature behaviour is documented in `@moduledoc`s; the design records behind
the party-role vocabulary, the interaction tracker and the suppliers/clients
model, and the market research behind them, live under `dev_docs/plans/`.

### Meetings on a project (V8, 2026-10-05)

The case: "two of us met the client for two hours, we discussed X, tasks A,
B, C came out of it" — logged once, visible in the CRM and on the project,
with the time in the project's ledger and the tasks linked back. The pieces
are in Conventions above (project mode, `ProjectsLink`, `InteractionLinks`).
Decided with a three-seat panel (grok, zai, codex): a real column over
jsonb for the project link; mention-only task links (an origin field is a
second truth that drifts — set it later only from the add-task flow if a
report needs it); time on others' behalf with the author in the metadata
and per-person minutes apart from the meeting's duration; events stay the
plan and interactions the record (an event → "log what happened" prefill
is the next slice, not built). Not built either: the "Add to project…"
menu on the hub, a date on the hub's own log-time modal.

Edit (later the same day): Edit on a project interaction loads the saved
parties as chips and the attendees' logged time as prefilled boxes
(`ProjectsLink.list_time/2` ← the ledger's `list_entries(metadata:)`);
Save changes amends a changed figure (`update_time/3`), removes one set to
0 (`delete_time/2`), and logs the attendees without an entry. The party
search offers the viewer as a "(you)" row on their own name — the same
party "Add me" stages (contact, else staff record, else free text).
Template guards on `@editing_uuid` must use `is_binary/1`: `and` on a
string raised `BadBooleanError` and took the drawer down, twice.

**A start and an end (2026-10-06, Max: "a start date and an end date …
same thing with planned meetings and interactions").** No new column: an
interaction stores a start (`occurred_at`) and whole minutes
(`duration_minutes`), and the end is those two read together
(`Interaction.ended_at/1`). The composer has an "Ended (optional)" field on
every page; in a project it and the length follow each other
(`sync_span/2`, keyed on the change event's `_target`: a new end sets the
length, a new length or a moved start sets the end), and on save the end is
read once more against the start — one that is not after it is said, never
saved as "no length". Outside a project the end is the only way to give a
length. Feed rows and the CRM timeline show the span
(`InteractionHelpers.format_span/3`: the end's time alone on the same local
day). "Plan ahead" takes an optional end too (`ends_at` on the project
event; empty when nobody knows how long it will take), and "Log what
happened" prefills the end and the length from the plan. The API answers
`ended_at` and accepts it in place of `duration_minutes` (both sent must
agree; an end needs a start to be measured from).

Recent people beside "Add me" (2026-10-07; Max's idea of 10-05): the
composer offers the people this page's interactions involved lately
(`recent_parties/2`: newest first, each once, six at most, from the feed
already loaded; the viewer and a contact page's own contact left out) as
one-click chips (`stage_recent`). A chip is staged as it was saved
(contact, staff or free text) and leaves the row once staged.

## Versioning & releases

SemVer. The version is single-sourced in `mix.exs` (`@version`); `version/0`
reads it at compile time and the behaviour test asserts against
`Mix.Project.config()[:version]`, so nothing else needs bumping.

Release procedure (the steps the maintainer runs):

1. Bump `@version` in `mix.exs`; add a `CHANGELOG.md` entry headed `## x.y.z - YYYY-MM-DD`.
2. `mix precommit` clean.
3. Commit (`"Bump version to x.y.z"`) and push; verify the push landed.
4. `mix hex.publish`.
5. Tag, matching the form of the newest existing tag (`git tag --sort=-creatordate | head -1` shows it), and push the tag.
6. GitHub release via `gh release create` if the repo does those (`gh release list` shows whether it does).

Tags are immutable pointers: never tag before the commit is pushed and the
publish has succeeded.

## Pull requests & commits

- Commit messages start with an action verb (`Add`, `Update`, `Fix`, `Remove`, `Merge`).
- Version bumps and CHANGELOG entries land with the release commit on upstream, not in feature PRs.
- **PR reviews:** `dev_docs/pull_requests/{year}/{pr_number}-{slug}/{AGENT}_REVIEW.md` (`CLAUDE_REVIEW.md` for Claude); `FOLLOW_UP.md` in the same folder records how each finding was resolved. Severities: `BUG - CRITICAL/HIGH/MEDIUM`, `IMPROVEMENT - HIGH/MEDIUM`, `NITPICK`.
- **Every other review and note** (a release review, a review of direct commits, a handoff, a plan): see "dev_docs" below. `dev_docs/pull_requests/` holds pull requests only.

## dev_docs

Notes for people and agents working on this repository; the same rules as
core's (`phoenix_kit/AGENTS.md`, "dev_docs"). `dev_docs/README.md` has the
same table with more words.

| What you are writing | Where it goes |
|---|---|
| A review of one pull request | `dev_docs/pull_requests/{year}/{pr_number}-{slug}/{AGENT}_REVIEW.md` |
| A release review (everything since the last release, before the next) | `dev_docs/release_reviews/{version}/{AGENT}_REVIEW.md` |
| Any other review (direct commits, a batch of merges, a topic, a week) | `dev_docs/reviews/{YYYY-MM-DD}-{topic}/{AGENT}_REVIEW.md` |
| A handoff, or a bug report or spec sent to or by core, a host or a module | `dev_docs/handoffs/{YYYY-MM-DD}-{topic}.md` |
| The design of a change (and the research behind it) | `dev_docs/plans/{YYYY-MM-DD}-{topic}.md` |
| The diagnosis of one bug | `dev_docs/investigations/{YYYY-MM-DD}-{topic}.md` |
| A pattern checked across the codebase | `dev_docs/audits/{YYYY-MM-DD}-{topic}-audit.md` |

- ⚠️ **`dev_docs/pull_requests/` holds pull requests only.** Every folder in it starts with a real PR number, one folder per PR (its slug from the PR's title). A review of anything that is not one PR goes to `release_reviews/` or `reviews/`. A review of several PRs at once writes one file per PR there and its summary in `reviews/`.
- **Only `pull_requests/` has a `{year}/` level.** `release_reviews/` is by version (`0.23.0`), `reviews/` by the day of the review and a topic (`2026-10-23-prelive`).
- **A release review is filed under the version it is for**, not under a date. The folder is made when the first review is written, and is used by every agent reviewing that release.
- **Each agent writes its own file** (`CLAUDE_REVIEW.md`, `CODEX_REVIEW.md`, `GROK_REVIEW.md`, …) and never edits another agent's. A second review of the same thing by the same agent is a new section in its own file, or a file with the date in its name (`CLAUDE_REVIEW_2026-07-31.md`). `FOLLOW_UP.md` is shared.
- **A review is written to its file, not only said in the chat.** A review that fixed things names the commits.
- **File names are dated and hyphenated** (`2026-07-12-crm-v2-parties-suppliers-clients.md`), never underscored.
- **Nothing is kept directly in `dev_docs/`** except `README.md`. A note that fits no folder is a handoff.
- **Moving a document:** `git mv` it, then fix the links to it (`git grep` the old path: plans, handoffs, other reviews, `CHANGELOG.md`, and comments in `lib/` and `test/` cite these paths).
- ⚠️ **`dev_docs/` is never published.** The Hex package is `package/0`'s `files` list; a document a host application needs goes into `README.md` or a moduledoc, never into `dev_docs/`.
