defmodule PhoenixKitCRM.Interactions do
  @moduledoc """
  Context for CRM interactions — the History/Interactions tab.

  Handles the logged interaction itself, its resolvable "involved parties"
  (flat list, no per-party role), the as-of-then `party_snapshot` captured on
  save, and the reverse "all interactions involving this contact" query
  (subject OR party).
  """

  use Gettext, backend: PhoenixKitCRM.Gettext

  import Ecto.Query, warn: false
  require Logger

  alias PhoenixKit.RepoHelper
  alias PhoenixKitCRM.Activity
  alias PhoenixKitCRM.Attachments
  alias PhoenixKitCRM.Contacts
  alias PhoenixKitCRM.InteractionNotifier
  alias PhoenixKitCRM.Paths
  alias PhoenixKitCRM.PubSub
  alias PhoenixKitCRM.Schemas.{Company, CompanyMembership, Contact, Interaction, InteractionParty}
  alias PhoenixKitCRM.StaffLink

  defp repo, do: RepoHelper.repo()

  @doc """
  Lists every interaction that involves the given contact — whether they are
  the **anchor** (`interactions.contact_uuid`) or an **involved party**
  (`interaction_parties.contact_uuid`). Newest first; parties and the company
  anchor preloaded (a company-anchored interaction reaches this feed through
  the party arm, and the page needs the company to say why the row is there).
  Rows whose anchor (company, or another contact) is trashed are hidden —
  the same visibility rule every roster and feed applies.

  ## Options
    * `:limit` — cap the rows read (newest first); same contract as
      `list_for_company/2`.
    * `:statuses` — only these statuses, filtered before the limit.
  """
  @spec list_involving(UUIDv7.t() | String.t() | nil, keyword()) :: [Interaction.t()]
  def list_involving(contact_uuid, opts \\ []) do
    case Ecto.UUID.cast(contact_uuid) do
      {:ok, _} ->
        party_subq =
          from(p in InteractionParty,
            where: p.contact_uuid == ^contact_uuid,
            select: p.interaction_uuid
          )

        Interaction
        |> where([i], i.contact_uuid == ^contact_uuid or i.uuid in subquery(party_subq))
        |> join(:left, [i], co in Company, on: co.uuid == i.company_uuid)
        |> join(:left, [i], ac in Contact, on: ac.uuid == i.contact_uuid)
        |> where([i, co], is_nil(i.company_uuid) or co.status != "trashed")
        # Another contact's interaction reached through the party arm hides
        # with its trashed anchor; the contact's own rows stay (its page can
        # be opened while it is in the trash).
        |> where(
          [i, _co, ac],
          is_nil(i.contact_uuid) or i.contact_uuid == ^contact_uuid or ac.status != "trashed"
        )
        |> filter_statuses(opts[:statuses])
        |> order_by([i], desc: i.occurred_at, desc: i.inserted_at)
        |> maybe_limit(opts[:limit])
        |> repo().all()
        |> repo().preload([
          :company,
          parties: from(p in InteractionParty, order_by: p.position)
        ])

      :error ->
        []
    end
  end

  @doc """
  A company's interaction feed. One query — the two arms are combined so
  ordering and `:limit` apply to the merged result (limiting per arm skews
  the window).

  ## Options
    * `:scope` — `:all` (default): company-anchored plus interactions whose
      anchor contact is a CURRENT live member; `:company`: company-anchored
      only; `:members`: the member rollup only (the pre-V05 tab's meaning —
      member-as-anchor, never mere party involvement, or the company would
      inherit its people's unrelated calls).
    * `:limit` — cap the rows read; same contract as `list_for_contacts/2`.
    * `:statuses` — only these statuses, filtered before the limit.

  `list_for_contacts/2` remains the member-rollup primitive other consumers
  call with explicit uuids; this wraps the membership lookup and the
  company arm.
  """
  @spec list_for_company(UUIDv7.t() | String.t() | nil, keyword()) :: [Interaction.t()]
  def list_for_company(company_uuid, opts \\ []) do
    case Ecto.UUID.cast(company_uuid) do
      {:ok, _} ->
        scope = Keyword.get(opts, :scope, :all)

        Interaction
        |> where(^company_scope_condition(scope, company_uuid))
        |> filter_statuses(opts[:statuses])
        |> order_by([i], desc: i.occurred_at, desc: i.inserted_at)
        |> maybe_limit(opts[:limit])
        |> repo().all()
        |> repo().preload([
          :contact,
          :company,
          parties: from(p in InteractionParty, order_by: p.position)
        ])

      :error ->
        []
    end
  end

  @doc """
  The interactions logged on a project (V8 `project_uuid`), newest first,
  anchor and parties preloaded. Powers the projects hub's Client tab. The
  partial index `idx_crm_interactions_project` is exactly this query.

  ## Options
    * `:limit` — cap the rows read (the tab passes one).
    * `:statuses` — only these statuses, filtered before the limit.
    * `:since` — only starts after this datetime.
    * `:updated_since` — only rows changed at or after this datetime.
    * `:order` — `:asc` for soonest first; defaults to `:desc`.
    * `:client` — the project's client company: the list then also holds
      what OTHER projects logged with that company (`project_condition/2`).
      A meeting is about the client; the project is only where it was
      written down, so a project that was split off, or a second project
      for the same client, still reads the history its tasks point at.
      Interactions logged in the CRM with no project stay the CRM's.
  """
  @spec list_for_project(binary(), keyword()) :: [Interaction.t()]
  def list_for_project(project_uuid, opts \\ []) do
    case Ecto.UUID.cast(project_uuid) do
      {:ok, _} ->
        Interaction
        |> where(^project_condition(project_uuid, client_uuid(opts[:client])))
        |> visible_anchors()
        |> filter_project_rows(opts)
        |> order_by([i], [{^Keyword.get(opts, :order, :desc), i.occurred_at}])
        |> order_by([i], [{^Keyword.get(opts, :order, :desc), i.inserted_at}, asc: i.uuid])
        |> maybe_limit(opts[:limit])
        |> repo().all()
        |> repo().preload([
          :contact,
          :company,
          parties: from(p in InteractionParty, order_by: p.position)
        ])

      :error ->
        []
    end
  end

  defp filter_statuses(query, nil), do: query

  defp filter_statuses(query, statuses) when is_list(statuses),
    do: where(query, [i], i.status in ^statuses)

  defp filter_project_rows(query, opts) do
    Enum.reduce(opts, query, fn
      {:statuses, statuses}, query when is_list(statuses) ->
        where(query, [i], i.status in ^statuses)

      {:since, %DateTime{} = since}, query ->
        where(query, [i], i.occurred_at > ^since)

      {:updated_since, %DateTime{} = since}, query ->
        where(query, [i], i.updated_at >= ^since)

      _, query ->
        query
    end)
  end

  @doc """
  One visible interaction of a project, or nil (including trashed anchors).
  With `client:` (the project's client company), also one another project
  logged with that company — readable here, written only where it was
  logged (`i.project_uuid` says where).
  """
  @spec get_for_project(binary(), binary(), keyword()) :: Interaction.t() | nil
  def get_for_project(project_uuid, interaction_uuid, opts \\ []) do
    with {:ok, project_uuid} <- Ecto.UUID.cast(project_uuid),
         {:ok, interaction_uuid} <- Ecto.UUID.cast(interaction_uuid) do
      Interaction
      |> where(^project_condition(project_uuid, client_uuid(opts[:client])))
      |> where([i], i.uuid == ^interaction_uuid)
      |> visible_anchors()
      |> repo().one()
      |> repo().preload([:parties])
    else
      _ -> nil
    end
  end

  @doc "Interaction uuid → the project it was logged on, for the rows that have one."
  @spec projects_of([String.t()]) :: %{String.t() => String.t()}
  def projects_of(uuids) when is_list(uuids) do
    uuids = Enum.filter(uuids, &match?({:ok, _}, Ecto.UUID.cast(&1)))

    from(i in Interaction,
      where: i.uuid in ^uuids and not is_nil(i.project_uuid),
      select: {i.uuid, i.project_uuid}
    )
    |> repo().all()
    |> Map.new()
  end

  @doc """
  The condition "this project's own, or another project's with the same
  client company" as a dynamic, for a query bound to the interaction as
  its first binding. Without a client it is the project's own rows only.
  """
  @spec project_condition(binary() | [binary()], binary() | nil) :: Ecto.Query.dynamic_expr()
  def project_condition(project_uuids, client) when is_list(project_uuids) do
    own = dynamic([i], i.project_uuid in ^project_uuids)

    if client,
      do: dynamic([i], ^own or (i.company_uuid == ^client and not is_nil(i.project_uuid))),
      else: own
  end

  def project_condition(project_uuid, client), do: project_condition([project_uuid], client)

  defp client_uuid(uuid) when is_binary(uuid) do
    case Ecto.UUID.cast(uuid) do
      {:ok, uuid} -> uuid
      :error -> nil
    end
  end

  defp client_uuid(_), do: nil

  defp visible_anchors(query) do
    query
    |> join(:left, [i], c in Contact, on: c.uuid == i.contact_uuid)
    |> join(:left, [i, c], co in Company, on: co.uuid == i.company_uuid)
    |> where(
      [i, c, co],
      (not is_nil(i.contact_uuid) and c.status != "trashed") or
        (not is_nil(i.company_uuid) and co.status != "trashed")
    )
  end

  defp company_scope_condition(:company, company_uuid),
    do: dynamic([i], i.company_uuid == ^company_uuid)

  defp company_scope_condition(:members, company_uuid),
    do: dynamic([i], i.contact_uuid in subquery(live_member_uuids(company_uuid)))

  defp company_scope_condition(:all, company_uuid) do
    dynamic(
      [i],
      i.company_uuid == ^company_uuid or
        i.contact_uuid in subquery(live_member_uuids(company_uuid))
    )
  end

  # The roster's visibility rule (`Companies.list_memberships/1`), as a
  # subquery: memberships whose contact is trashed don't count.
  defp live_member_uuids(company_uuid) do
    from(m in CompanyMembership,
      join: ct in Contact,
      on: ct.uuid == m.contact_uuid,
      where: m.company_uuid == ^company_uuid and ct.status != "trashed",
      select: m.contact_uuid
    )
  end

  @doc "UUIDs of the interactions a contact is the subject of (for the Files rollup)."
  @spec interaction_uuids_for_contact(binary()) :: [binary()]
  def interaction_uuids_for_contact(contact_uuid) do
    case Ecto.UUID.cast(contact_uuid) do
      {:ok, _} ->
        from(i in Interaction, where: i.contact_uuid == ^contact_uuid, select: i.uuid)
        |> repo().all()

      :error ->
        []
    end
  end

  @doc """
  Interactions logged on any of the given contacts (as subject), newest first,
  with the subject contact + parties preloaded. Powers the company's aggregated
  read-only interactions feed.

  ## Options
    * `:limit` — cap the rows read. Callers that only show the newest few
      (the projects Client tab) must pass it: without a limit this reads the
      company's whole interaction history, preloads included, to throw all
      but the head away.
  """
  @spec list_for_contacts([binary()], keyword()) :: [Interaction.t()]
  def list_for_contacts(contact_uuids, opts \\ [])

  def list_for_contacts([], _opts), do: []

  def list_for_contacts(contact_uuids, opts) do
    Interaction
    |> where([i], i.contact_uuid in ^contact_uuids)
    |> order_by([i], desc: i.occurred_at, desc: i.inserted_at)
    |> maybe_limit(opts[:limit])
    |> repo().all()
    |> repo().preload([:contact, parties: from(p in InteractionParty, order_by: p.position)])
  end

  defp maybe_limit(query, n) when is_integer(n) and n > 0, do: limit(query, ^n)
  defp maybe_limit(query, _), do: query

  @doc """
  The newest interactions across the whole CRM, anchor preloaded (contact or
  company). Powers the overview's recent feed, so it stays deliberately
  narrow: capped rows, no parties preload. Interactions whose anchor is
  trashed are excluded — the same visibility rule every roster and count
  applies, and each row links to its anchor's page.

  ## Options
    * `:limit` — rows to return (default 6)
  """
  @spec list_recent(keyword()) :: [Interaction.t()]
  def list_recent(opts \\ []) do
    Interaction
    |> join(:left, [i], c in Contact, on: c.uuid == i.contact_uuid)
    |> join(:left, [i, c], co in Company, on: co.uuid == i.company_uuid)
    |> where(
      [i, c, co],
      (not is_nil(i.contact_uuid) and c.status != "trashed") or
        (not is_nil(i.company_uuid) and co.status != "trashed")
    )
    # A plan is not contact that happened: it has its own list.
    |> where([i], i.status != "planned")
    |> order_by([i], desc: i.occurred_at, desc: i.inserted_at)
    |> limit(^Keyword.get(opts, :limit, 6))
    |> repo().all()
    |> repo().preload([:contact, :company])
  end

  @doc """
  What is planned across the whole CRM, soonest first — including plans
  past their time that nobody has said the outcome of (they sort first, and
  `Interaction.overdue?/2` tells them apart). Anchor and parties preloaded;
  trashed anchors excluded, as everywhere.

  ## Options
    * `:limit` — rows to return (default 6)
  """
  @spec list_planned(keyword()) :: [Interaction.t()]
  def list_planned(opts \\ []) do
    Interaction
    |> where([i], i.status == "planned")
    |> visible_anchors()
    |> order_by([i], asc: i.occurred_at, asc: i.inserted_at)
    |> limit(^Keyword.get(opts, :limit, 6))
    |> repo().all()
    |> repo().preload([
      :contact,
      :company,
      parties: from(p in InteractionParty, order_by: p.position)
    ])
  end

  @doc """
  Total logged interactions — what happened and what was cancelled, not what
  is still planned. Interactions have no soft-delete status.
  """
  @spec count_interactions() :: non_neg_integer()
  def count_interactions,
    do: Interaction |> where([i], i.status != "planned") |> repo().aggregate(:count, :uuid)

  # ── Anchor-cascade cleanup ──────────────────────────────────────────
  #
  # Hard-deleting a company or contact removes its anchored interactions via
  # the DB CASCADE, which bypasses `delete_interaction/2` — the only path
  # that purges the interaction's media folder and broadcasts the deletion.
  # The parent-delete contexts collect the doomed rows inside their
  # transaction and hand them here after the commit.

  @doc """
  The interactions a parent's hard-delete will cascade away — collect BEFORE
  the delete (parties preloaded, for the deletion broadcast fan-out), then
  pass the result to `cleanup_cascaded/1` once the parent delete commits.
  """
  @spec collect_for_cascade(:company | :contact, binary()) :: [Interaction.t()]
  def collect_for_cascade(:company, uuid) do
    Interaction |> where([i], i.company_uuid == ^uuid) |> repo().all() |> repo().preload(:parties)
  end

  def collect_for_cascade(:contact, uuid) do
    Interaction |> where([i], i.contact_uuid == ^uuid) |> repo().all() |> repo().preload(:parties)
  end

  @doc """
  Post-cascade cleanup: purge each cascaded interaction's media folder and
  broadcast its deletion so open feeds (party contacts, the company feed)
  drop the rows. No per-row activity entry — the parent's own deletion is
  the logged event. Best-effort, like the lifecycle path it mirrors.
  """
  @spec cleanup_cascaded([Interaction.t()]) :: :ok
  def cleanup_cascaded(interactions) do
    Enum.each(interactions, fn i ->
      Attachments.purge_interaction_media(i.uuid)
      PubSub.broadcast_interaction(:interaction_deleted, i)
    end)
  end

  @doc """
  Tells every party contact's open feed that a company's soft-delete state
  flipped — `list_involving/2` hides a trashed company's anchored rows, and
  without this the open pages stay stale until reload.
  """
  @spec notify_company_visibility(binary()) :: :ok
  def notify_company_visibility(company_uuid) do
    contact_uuids =
      from(p in InteractionParty,
        join: i in Interaction,
        on: i.uuid == p.interaction_uuid,
        where: i.company_uuid == ^company_uuid and not is_nil(p.contact_uuid),
        distinct: true,
        select: p.contact_uuid
      )
      |> repo().all()

    PubSub.broadcast_company_visibility(company_uuid, contact_uuids)
    notify_project_visibility(:company, company_uuid)
  end

  @doc """
  Tells every party contact's open feed that another contact's soft-delete
  state flipped: `list_involving/2` hides the rows anchored on a trashed
  contact, the way it does a trashed company's. Best-effort: the contact's
  status has already committed.
  """
  @spec notify_contact_visibility(binary()) :: :ok
  def notify_contact_visibility(contact_uuid) do
    from(p in InteractionParty,
      join: i in Interaction,
      on: i.uuid == p.interaction_uuid,
      where: i.contact_uuid == ^contact_uuid,
      where: not is_nil(p.contact_uuid) and p.contact_uuid != ^contact_uuid,
      distinct: p.contact_uuid,
      select: {p.interaction_uuid, p.contact_uuid}
    )
    |> repo().all()
    |> Enum.each(fn {interaction_uuid, party_uuid} ->
      PubSub.broadcast_to_contacts(:interaction_updated, interaction_uuid, [party_uuid])
    end)

    notify_project_visibility(:contact, contact_uuid)
  rescue
    _ -> :ok
  end

  @doc "Refreshes project feeds when an interaction anchor is trashed or restored."
  @spec notify_project_visibility(:company | :contact, binary()) :: :ok
  def notify_project_visibility(kind, uuid) when kind in [:company, :contact] do
    anchor_field = if kind == :company, do: :company_uuid, else: :contact_uuid

    from(i in Interaction,
      where: field(i, ^anchor_field) == ^uuid and not is_nil(i.project_uuid),
      distinct: i.project_uuid,
      select: {i.uuid, i.project_uuid}
    )
    |> repo().all()
    |> Enum.each(fn {interaction_uuid, project_uuid} ->
      PubSub.broadcast_to_project_feed(:interaction_updated, interaction_uuid, project_uuid)
    end)

    :ok
  rescue
    _ -> :ok
  end

  @spec get_interaction(UUIDv7.t() | String.t() | nil) :: Interaction.t() | nil
  def get_interaction(uuid) do
    with {:ok, _} <- Ecto.UUID.cast(uuid),
         %Interaction{} = interaction <- repo().get(Interaction, uuid) do
      repo().preload(interaction, [:parties])
    else
      _ -> nil
    end
  end

  @doc """
  Form-tracking changeset. Dispatches on persistence: a fresh struct gets the
  create changeset (anchor fields castable), a loaded one the update
  changeset (anchor immutable) — handing a form the create changeset for an
  edit would collect anchor fields that `update_interaction/4` then silently
  drops.
  """
  @spec change_interaction(Interaction.t(), map()) :: Ecto.Changeset.t()
  def change_interaction(interaction, attrs \\ %{})

  def change_interaction(%Interaction{uuid: nil} = interaction, attrs),
    do: Interaction.changeset(interaction, attrs)

  def change_interaction(%Interaction{} = interaction, attrs),
    do: Interaction.update_changeset(interaction, attrs)

  @doc """
  Creates an interaction and (re)builds its party list. `party_inputs` is a
  list of maps with `:raw_name` (required) and an optional resolved reference
  (`:contact_uuid` OR `:staff_person_uuid`). The snapshot is captured here.
  """
  @spec create_interaction(map(), [map()], [binary()]) ::
          {:ok, Interaction.t()} | {:error, Ecto.Changeset.t()}
  def create_interaction(attrs, party_inputs \\ [], file_uuids \\ []) do
    result =
      repo().transaction(fn ->
        case %Interaction{} |> Interaction.changeset(attrs) |> repo().insert() do
          {:ok, interaction} ->
            replace_parties(interaction, party_inputs)
            repo().preload(interaction, [:parties], force: true)

          {:error, changeset} ->
            repo().rollback(changeset)
        end
      end)

    case result do
      {:ok, interaction} = ok ->
        # Attach staged files + log the audit entry BEFORE broadcasting, so a
        # subscriber reloading off the broadcast already sees both the attached
        # files (rendered from the folder) and the Events-tab activity row.
        attach_files(interaction, file_uuids, attrs["owner_user_uuid"])

        if Interaction.planned?(interaction) do
          "crm.interaction_planned"
          |> log_interaction(interaction, notification: planned_text(interaction))
          |> InteractionNotifier.fan_out(InteractionNotifier.party_user_uuids(interaction))
        else
          log_interaction("crm.interaction_logged", interaction)
        end

        PubSub.broadcast_interaction(:interaction_created, interaction)
        ok

      other ->
        other
    end
  end

  # Best-effort: move the composer's staged files into the interaction's
  # folder. Best-effort must still be LOUD — the interaction save has already
  # succeeded and the composer cleared its staged list, so a swallowed
  # failure here is silent data loss with no trace (the exact bug class that
  # hid the dropzone for weeks).
  defp attach_files(_interaction, [], _actor), do: :ok

  defp attach_files(%Interaction{} = interaction, file_uuids, actor_uuid) do
    case Attachments.ensure_interaction_folder(interaction.uuid, actor_uuid) do
      {:ok, folder_uuid} ->
        # attach/2 logs its own per-file failures and always returns :ok.
        Enum.each(file_uuids, &Attachments.attach(&1, folder_uuid))

      other ->
        Logger.warning(
          "[CRM] no attachment folder for interaction #{interaction.uuid} — #{length(file_uuids)} staged file(s) dropped: #{inspect(other)}"
        )
    end
  end

  @spec update_interaction(Interaction.t(), map(), [map()] | nil, keyword()) ::
          {:ok, Interaction.t()} | {:error, Ecto.Changeset.t()}
  def update_interaction(%Interaction{} = interaction, attrs, party_inputs \\ nil, opts \\ []) do
    # Capture the OLD involved contacts before we replace parties / change the
    # subject, so anyone dropped by this edit still gets a refresh to remove it.
    interaction = repo().preload(interaction, :parties)
    old_uuids = PubSub.involved_contact_uuids(interaction)

    result =
      repo().transaction(fn ->
        case interaction |> Interaction.update_changeset(attrs) |> repo().update() do
          {:ok, updated} ->
            reconcile_parties(updated, party_inputs)
            repo().preload(updated, [:parties], force: true)

          {:error, changeset} ->
            repo().rollback(changeset)
        end
      end)

    case result do
      {:ok, updated} = ok ->
        log_change(interaction, updated, opts)

        PubSub.broadcast_to_contacts(
          :interaction_updated,
          updated.uuid,
          old_uuids ++ PubSub.involved_contact_uuids(updated)
        )

        # The anchor is immutable (update_changeset never casts it), so the
        # same company feed that saw the create sees the edit.
        PubSub.broadcast_to_company_feed(:interaction_updated, updated.uuid, updated.company_uuid)

        [interaction.project_uuid, updated.project_uuid]
        |> Enum.uniq()
        |> Enum.each(&PubSub.broadcast_to_project_feed(:interaction_updated, updated.uuid, &1))

        ok

      other ->
        other
    end
  end

  @spec delete_interaction(Interaction.t(), keyword()) ::
          {:ok, Interaction.t()} | {:error, Ecto.Changeset.t()}
  def delete_interaction(%Interaction{} = interaction, opts \\ []) do
    # Force parties loaded (works for any caller, not just the component path) so
    # every involved contact's feed is reached even though the row is now gone.
    interaction = repo().preload(interaction, :parties)

    case repo().delete(interaction) do
      {:ok, _deleted} = ok ->
        # Cascade the interaction's attachment folder (best-effort).
        Attachments.purge_interaction_media(interaction.uuid)
        log_interaction("crm.interaction_deleted", interaction, opts)
        PubSub.broadcast_interaction(:interaction_deleted, interaction)
        ok

      error ->
        error
    end
  end

  # The anchor's Events feed audit entry for an interaction lifecycle event.
  # Logged in the context (not the LiveView) so it's written before the realtime
  # broadcast and so every path records it. The actor defaults to the interaction
  # owner; callers thread the acting user via `opts[:actor_uuid]`. Best-effort via
  # the Activity wrapper. Only the type + short subject are recorded (never the
  # free-text body). The resource follows the anchor — a company-anchored
  # interaction is the company's lifecycle event, and appears on ITS Events
  # tab; member/party contacts get the realtime broadcast, not a duplicate
  # activity entry.
  defp log_interaction(action, %Interaction{} = interaction, opts \\ []) do
    {resource_type, resource_uuid} =
      if interaction.company_uuid,
        do: {"crm_company", interaction.company_uuid},
        else: {"crm_contact", interaction.contact_uuid}

    # No `target_uuid`: core treats it as the affected *user* and fans out a
    # notification, but an interaction isn't a user — setting it to the
    # interaction uuid just triggers a failed notification insert. The interaction
    # is referenced in metadata instead.
    Activity.log(action,
      actor_uuid: Keyword.get(opts, :actor_uuid) || interaction.owner_user_uuid,
      resource_type: resource_type,
      resource_uuid: resource_uuid,
      metadata:
        %{
          "interaction_uuid" => interaction.uuid,
          "interaction_type" => interaction.interaction_type,
          "subject" => interaction.subject,
          "status" => interaction.status
        }
        |> Map.merge(Keyword.get(opts, :metadata, %{}))
        |> put_notification(Keyword.get(opts, :notification), resource_type, resource_uuid)
    )
  end

  # What a notified person reads and where it takes them: the anchor's page,
  # interactions tab. Only set on the entries that are fanned out.
  defp put_notification(metadata, nil, _type, _uuid), do: metadata

  defp put_notification(metadata, text, type, uuid) do
    path = if type == "crm_company", do: Paths.company(uuid), else: Paths.contact(uuid)

    metadata
    |> Map.put("notification_text", text)
    |> Map.put("notification_link", path <> "?tab=interactions")
  end

  # ── What an edit was (V9) ───────────────────────────────────────────
  #
  # The row is the same one from plan to record, so the activity trail is
  # where its history lives: each entry says what the status was and is,
  # and a moved plan carries the start it was moved from. The people a plan
  # involves hear about three things — being added to it, it moving, it
  # being cancelled — and nothing about ordinary edits of a record.
  defp log_change(%Interaction{} = before, %Interaction{} = now, opts) do
    meta = %{"status_from" => before.status}

    case change_kind(before, now) do
      :planned ->
        "crm.interaction_planned"
        |> log_interaction(now, opts ++ [metadata: meta, notification: planned_text(now)])
        |> InteractionNotifier.fan_out(InteractionNotifier.party_user_uuids(now))

      :logged ->
        log_interaction("crm.interaction_logged", now, opts ++ [metadata: meta])

      :cancelled ->
        "crm.interaction_cancelled"
        |> log_interaction(now, opts ++ [metadata: meta, notification: cancelled_text(now)])
        |> InteractionNotifier.fan_out(InteractionNotifier.party_user_uuids(now))

      :moved ->
        meta = Map.put(meta, "moved_from", DateTime.to_iso8601(before.occurred_at))

        "crm.interaction_moved"
        |> log_interaction(now, opts ++ [metadata: meta, notification: moved_text(now)])
        |> InteractionNotifier.fan_out(InteractionNotifier.party_user_uuids(now))

      :updated ->
        log_interaction("crm.interaction_updated", now, opts ++ [metadata: meta])
        notify_added(before, now, opts)
    end
  end

  defp change_kind(%{status: "planned"}, %{status: "happened"}), do: :logged

  defp change_kind(%{status: from}, %{status: "planned"}) when from != "planned",
    do: :planned

  defp change_kind(%{status: from}, %{status: "cancelled"}) when from != "cancelled",
    do: :cancelled

  defp change_kind(%{status: "planned", occurred_at: a}, %{status: "planned", occurred_at: b}) do
    if DateTime.compare(a, b) == :eq, do: :updated, else: :moved
  end

  defp change_kind(_before, _now), do: :updated

  # People added to a plan that already existed: their own entry, so the
  # ones who were there before are not told again.
  defp notify_added(%Interaction{} = before, %Interaction{status: "planned"} = now, opts) do
    added =
      InteractionNotifier.party_user_uuids(now) -- InteractionNotifier.party_user_uuids(before)

    if added != [] do
      "crm.interaction_planned"
      |> log_interaction(now, opts ++ [notification: planned_text(now)])
      |> InteractionNotifier.fan_out(added)
    end

    :ok
  end

  defp notify_added(_before, _now, _opts), do: :ok

  defp planned_text(i),
    do:
      gettext("You are in a planned %{type}",
        type: String.downcase(Interaction.type_label(i.interaction_type))
      )

  defp moved_text(i),
    do:
      gettext("A planned %{type} you are in was moved",
        type: String.downcase(Interaction.type_label(i.interaction_type))
      )

  defp cancelled_text(i),
    do:
      gettext("A %{type} you are in was cancelled",
        type: String.downcase(Interaction.type_label(i.interaction_type))
      )

  # ── Party reconciliation + snapshot ─────────────────────────────────

  # `nil` = the caller isn't touching parties (keep them as-is). An explicit list
  # (including `[]` to clear) reconciles them, preserving frozen snapshots.
  defp reconcile_parties(_interaction, nil), do: :ok

  defp reconcile_parties(interaction, party_inputs) when is_list(party_inputs),
    do: replace_parties(interaction, party_inputs)

  defp replace_parties(%Interaction{uuid: interaction_uuid}, party_inputs) do
    # Carry forward the snapshot frozen at log time for any party that's still
    # present, so editing an interaction doesn't silently rewrite a party's
    # profile to its *current* role/company. Only genuinely new parties get a
    # fresh snapshot. (Empty on create — nothing to preserve.)
    prior_snapshots =
      from(p in InteractionParty, where: p.interaction_uuid == ^interaction_uuid)
      |> repo().all()
      |> Map.new(&{party_identity(&1), &1.party_snapshot})

    from(p in InteractionParty, where: p.interaction_uuid == ^interaction_uuid)
    |> repo().delete_all()

    party_inputs
    |> Enum.reject(&blank_party?/1)
    |> Enum.with_index()
    |> Enum.each(fn {input, idx} ->
      snapshot = Map.get(prior_snapshots, input_identity(input)) || build_snapshot(input)

      changeset =
        InteractionParty.changeset(%InteractionParty{}, %{
          "interaction_uuid" => interaction_uuid,
          "raw_name" => party_raw_name(input),
          "contact_uuid" => input[:contact_uuid],
          "staff_person_uuid" => input[:staff_person_uuid],
          "party_snapshot" => snapshot,
          "position" => idx
        })

      # Inside a transaction — roll the whole interaction back on a bad party
      # (e.g. over-length free text) instead of raising out of the LiveView.
      case repo().insert(changeset) do
        {:ok, _party} -> :ok
        {:error, cs} -> repo().rollback(cs)
      end
    end)
  end

  # Stable identity of a party (resolved contact, resolved staff person, or its
  # free-text name) — used to match an edit's inputs back to the existing parties
  # so their frozen snapshots survive.
  defp party_identity(%InteractionParty{contact_uuid: c}) when is_binary(c), do: {:contact, c}
  defp party_identity(%InteractionParty{staff_person_uuid: s}) when is_binary(s), do: {:staff, s}
  defp party_identity(%InteractionParty{raw_name: n}), do: {:raw, n && String.trim(n)}

  defp input_identity(input) do
    cond do
      is_binary(input[:contact_uuid]) -> {:contact, input[:contact_uuid]}
      is_binary(input[:staff_person_uuid]) -> {:staff, input[:staff_person_uuid]}
      true -> {:raw, party_raw_name(input)}
    end
  end

  defp blank_party?(input), do: party_raw_name(input) in [nil, ""]

  defp party_raw_name(input), do: input[:raw_name] && String.trim(input[:raw_name])

  # Capture the party's profile "as it was then".
  defp build_snapshot(%{contact_uuid: contact_uuid}) when is_binary(contact_uuid) do
    case Contacts.get_contact(contact_uuid) do
      %Contact{} = contact -> contact_snapshot(contact)
      _ -> %{"source" => "crm_contact"}
    end
    |> stamp()
  end

  defp build_snapshot(%{staff_person_uuid: staff_uuid}) when is_binary(staff_uuid) do
    StaffLink.snapshot(staff_uuid) |> Map.put_new("source", "staff") |> stamp()
  end

  defp build_snapshot(_input), do: %{"source" => "free_text"} |> stamp()

  defp contact_snapshot(%Contact{} = contact) do
    membership = Contacts.primary_membership(contact)

    %{
      "source" => "crm_contact",
      "name" => Contact.display_name(contact),
      "company" => membership && membership.company && membership.company.name,
      "role_in_company" => membership && membership.role_in_company,
      "department" => membership && membership.department
    }
    |> Map.reject(fn {_k, v} -> is_nil(v) end)
  end

  defp stamp(map) do
    Map.put(
      map,
      "captured_at",
      DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    )
  end
end
