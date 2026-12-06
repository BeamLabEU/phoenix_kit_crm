defmodule PhoenixKitCRM.Schemas.Interaction do
  @moduledoc """
  A logged interaction ("client called, we discussed X") — a structured log
  entry (type + when + body) with N resolvable involved parties, anchored to
  exactly one record: a `Contact` OR (since V05) a `Company`.

  The **anchor** — the exclusive contact/company arc — is which record the
  interaction is *about*; the `subject` column is merely its title, hence the
  different word. "Anna at Acme" is a company-anchored interaction with Anna
  as an involved party. The anchor is immutable after creation
  (`update_changeset/2` never casts it): feeds, activity entries and
  broadcasts all key off it, so moving it would rewrite ownership everywhere.
  """

  use Ecto.Schema
  use PhoenixKit.SchemaPrefix
  use Gettext, backend: PhoenixKitCRM.Gettext
  import Ecto.Changeset

  alias PhoenixKit.Users.Auth.User
  alias PhoenixKitCRM.Schemas.{Company, Contact, InteractionParty}

  @primary_key {:uuid, UUIDv7, autogenerate: true}
  @foreign_key_type UUIDv7

  # `message` (V8): a chat or text — Telegram, WhatsApp, SMS — which is
  # neither a call nor an email and happens more than both.
  @types ~w(call email meeting message note other)

  # V9: `planned` is still to come, `happened` is the record (every row
  # before V9), `cancelled` did not take place. One row throughout — a plan
  # is logged by changing its status, never by writing a second row.
  @statuses ~w(planned happened cancelled)

  @type t :: %__MODULE__{
          uuid: UUIDv7.t() | nil,
          contact_uuid: UUIDv7.t() | nil,
          contact: Contact.t() | Ecto.Association.NotLoaded.t() | nil,
          company_uuid: UUIDv7.t() | nil,
          company: Company.t() | Ecto.Association.NotLoaded.t() | nil,
          interaction_type: String.t() | nil,
          occurred_at: DateTime.t() | nil,
          time_zone: String.t() | nil,
          subject: String.t() | nil,
          body: String.t() | nil,
          project_uuid: UUIDv7.t() | nil,
          duration_minutes: pos_integer() | nil,
          status: String.t(),
          planned_at: DateTime.t() | nil,
          location: String.t() | nil,
          owner_user_uuid: UUIDv7.t() | nil,
          owner_user: User.t() | Ecto.Association.NotLoaded.t() | nil,
          parties: [InteractionParty.t()] | Ecto.Association.NotLoaded.t(),
          metadata: map(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "phoenix_kit_crm_interactions" do
    field(:interaction_type, :string, default: "note")
    field(:occurred_at, :utc_datetime)
    # The zone `occurred_at` was typed in — an IANA id or a legacy offset, the
    # value as core keeps it — so the wall clock the person meant can be
    # re-resolved on its own. Nil on rows written before the column existed.
    field(:time_zone, :string)
    field(:subject, :string)
    field(:body, :string)
    # V8: the project this was logged on (a soft reference to the projects
    # module's project — no FK, see `Migrations`), and how long it took.
    # Per-attendee time is the projects ledger's business, not this row's.
    field(:project_uuid, UUIDv7)
    field(:duration_minutes, :integer)
    # V9. While `planned`, `occurred_at` is when it is meant to start and
    # `planned_at` follows it; once logged, `occurred_at` is when it really
    # started and `planned_at` keeps what was agreed. Nil on a row that was
    # never a plan.
    field(:status, :string, default: "happened")
    field(:planned_at, :utc_datetime)
    field(:location, :string)
    field(:metadata, :map, default: %{})

    belongs_to(:contact, Contact, foreign_key: :contact_uuid, references: :uuid)
    belongs_to(:company, Company, foreign_key: :company_uuid, references: :uuid)
    belongs_to(:owner_user, User, foreign_key: :owner_user_uuid, references: :uuid)

    has_many(:parties, InteractionParty,
      foreign_key: :interaction_uuid,
      on_delete: :delete_all,
      preload_order: [asc: :position]
    )

    timestamps(type: :utc_datetime)
  end

  @castable ~w(contact_uuid company_uuid interaction_type occurred_at time_zone subject body project_uuid duration_minutes location owner_user_uuid metadata)a
  @anchor_fields ~w(contact_uuid company_uuid)a

  @doc """
  CREATE-only changeset — the only one that casts the anchor fields. Anchor
  immutability is an application-level rule, not a DB constraint (the CHECK
  only pins exactly-one): reusing this changeset for an UPDATE would let
  attrs retarget the row to another anchor, silently moving it between
  feeds, activity ownership and broadcasts. Updates go through
  `update_changeset/2`.
  """
  @spec changeset(t() | Ecto.Changeset.t(t()), map()) :: Ecto.Changeset.t(t())
  def changeset(interaction, attrs) do
    interaction
    |> cast(attrs, @castable)
    |> cast(attrs, [:status], empty_values: [])
    |> maybe_default_occurred_at()
    |> validate_required([:interaction_type, :occurred_at])
    |> validate_anchor()
    |> validate_inclusion(:interaction_type, @types,
      message: "must be one of: #{Enum.join(@types, ", ")}"
    )
    |> validate_length(:subject, max: 255, count: :codepoints)
    |> validate_length(:time_zone, max: 64, count: :codepoints)
    |> validate_number(:duration_minutes, greater_than: 0, less_than_or_equal_to: 1440)
    |> validate_status()
    |> assoc_constraint(:contact)
    |> assoc_constraint(:company)
    |> assoc_constraint(:owner_user)
    |> check_constraint(:contact_uuid,
      name: :phoenix_kit_crm_interactions_anchor_xor,
      message: "must have exactly one anchor — a contact or a company"
    )
  end

  @doc """
  Changeset for edits. Never casts the anchor — see the moduledoc. A caller
  smuggling `contact_uuid`/`company_uuid` into `attrs` is silently ignored,
  which is the point.
  """
  @spec update_changeset(t() | Ecto.Changeset.t(t()), map()) :: Ecto.Changeset.t(t())
  def update_changeset(interaction, attrs) do
    interaction
    |> cast(attrs, @castable -- @anchor_fields)
    |> cast(attrs, [:status], empty_values: [])
    |> maybe_default_occurred_at()
    |> validate_required([:interaction_type, :occurred_at])
    |> validate_inclusion(:interaction_type, @types,
      message: "must be one of: #{Enum.join(@types, ", ")}"
    )
    |> validate_length(:subject, max: 255, count: :codepoints)
    |> validate_length(:time_zone, max: 64, count: :codepoints)
    |> validate_number(:duration_minutes, greater_than: 0, less_than_or_equal_to: 1440)
    |> validate_status()
    |> assoc_constraint(:owner_user)
  end

  # Exactly one anchor. Both errors land on visible fields so a form shows
  # them; the DB CHECK is the backstop, this is the 422 in front of the 500.
  defp validate_anchor(changeset) do
    contact = get_field(changeset, :contact_uuid)
    company = get_field(changeset, :company_uuid)

    cond do
      is_nil(contact) and is_nil(company) ->
        add_error(changeset, :contact_uuid, "an anchor (contact or company) is required")

      not is_nil(contact) and not is_nil(company) ->
        add_error(
          changeset,
          :company_uuid,
          "an interaction has one anchor — a contact or a company, not both"
        )

      true ->
        changeset
    end
  end

  # The status is one of three, and `planned_at` is kept here so no caller
  # has to: it follows the start for as long as the row is a plan, and is
  # left alone afterwards.
  defp validate_status(changeset) do
    changeset =
      changeset
      |> update_change(:location, &blank_to_nil/1)
      |> validate_required([:status])
      |> validate_length(:location, max: 200, count: :codepoints)
      |> validate_inclusion(:status, @statuses,
        message: "must be one of: #{Enum.join(@statuses, ", ")}"
      )
      |> check_constraint(:status, name: :phoenix_kit_crm_interactions_status_check)

    if get_field(changeset, :status) == "planned" do
      put_change(changeset, :planned_at, get_field(changeset, :occurred_at))
    else
      changeset
    end
  end

  defp blank_to_nil(v) when is_binary(v),
    do: if(String.trim(v) == "", do: nil, else: String.trim(v))

  defp blank_to_nil(v), do: v

  defp maybe_default_occurred_at(changeset) do
    case get_field(changeset, :occurred_at) do
      nil -> put_change(changeset, :occurred_at, DateTime.truncate(DateTime.utc_now(), :second))
      _ -> changeset
    end
  end

  @doc """
  When the interaction ended: its start plus its length. The row stores a
  start (`occurred_at`) and whole minutes (`duration_minutes`); the end is
  those two read together, and nil when no length was given.
  """
  @spec ended_at(t() | map()) :: DateTime.t() | nil
  def ended_at(%{occurred_at: %DateTime{} = at, duration_minutes: m})
      when is_integer(m) and m > 0,
      do: DateTime.add(at, m * 60, :second)

  def ended_at(_), do: nil

  @spec statuses() :: [String.t()]
  def statuses, do: @statuses

  @spec status_label(String.t()) :: String.t()
  def status_label("planned"), do: gettext("Planned")
  def status_label("happened"), do: gettext("Happened")
  def status_label("cancelled"), do: gettext("Cancelled")
  def status_label(other), do: other

  @doc "A plan: still to come, or past its time and waiting for an outcome."
  @spec planned?(t() | map()) :: boolean()
  def planned?(%{status: "planned"}), do: true
  def planned?(_), do: false

  @spec cancelled?(t() | map()) :: boolean()
  def cancelled?(%{status: "cancelled"}), do: true
  def cancelled?(_), do: false

  @doc """
  A plan whose time has passed with nothing said about it. Never stored and
  never flipped by a clock: time passing is not evidence that anything
  happened, so the row waits for a person to say.
  """
  @spec overdue?(t() | map(), DateTime.t()) :: boolean()
  def overdue?(interaction, now \\ DateTime.utc_now())

  def overdue?(%{status: "planned", occurred_at: %DateTime{} = at} = i, now),
    do: DateTime.compare(ended_at(i) || at, now) == :lt

  def overdue?(_, _now), do: false

  @spec types() :: [String.t()]
  def types, do: @types

  @spec type_label(String.t()) :: String.t()
  def type_label("call"), do: gettext("Call")
  def type_label("email"), do: gettext("Email")
  def type_label("meeting"), do: gettext("Meeting")
  def type_label("message"), do: gettext("Message")
  def type_label("note"), do: gettext("Note")
  def type_label("other"), do: gettext("Other")
  def type_label(other), do: other
end
