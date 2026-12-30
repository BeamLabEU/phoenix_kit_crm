defmodule PhoenixKitCRM.MigrationsTest do
  @moduledoc """
  Pins the module-owned migration chain (`migration_module/0` →
  `PhoenixKitCRM.Migrations`): V01 adopts all ten `phoenix_kit_crm_*`
  tables (shape-identical to core's live DDL — verified against
  `v135.ex`/`v138.ex`/`v148.ex`/`v151.ex`/`v152.ex` in core) and adds the
  one genuinely new object, `phoenix_kit_crm_companies.user_uuid` (+ its
  partial unique index).

  Split, same as the `PhoenixKit.Modules.Legal.Migrations` precedent:

    * pure unit tests (no DB) on `current_version/0`, the prefix guard,
      and the SQL-as-data (`up_statements/1`) — including the
      idempotency proof: `execute/1` requires a live migration runner
      process (confirmed empirically — calling `Migrations.up/1`
      directly outside `Ecto.Migrator` raises `"could not find
      migration runner process"`), so "does calling `up` twice not
      raise" is proven at the SQL level (every statement is guarded)
      rather than by a second bare call;
    * DB-backed integration tests asserting the NEW effects only — the
      ten tables are already adopted by `test_helper.exs` at boot (via
      `Ecto.Migrator.run/4` against `PhoenixKitCRM.Test.SchemaMigration`,
      the same wrapper `mix phoenix_kit.update` uses in production
      through a real migration runner), so these tests do not re-create
      them.
  """

  use ExUnit.Case, async: true

  alias PhoenixKitCRM.Migrations

  describe "current_version/0 and version_table/0" do
    test "current_version is 11" do
      assert Migrations.current_version() == 11
    end

    test "version_table is the contacts table (the marker carrier)" do
      assert Migrations.version_table() == "phoenix_kit_crm_contacts"
    end
  end

  describe "prefix guard" do
    test "rejects a prefix that cannot be safely interpolated into DDL" do
      for bad <- ["public.\"; DROP TABLE x; --", "1st", "a-b", "", "bad;drop"] do
        assert_raise ArgumentError, fn -> Migrations.up_statements(bad) end
        assert_raise ArgumentError, fn -> Migrations.down_statements(bad, 0) end
      end
    end

    test "accepts a plain schema-safe prefix" do
      assert is_list(Migrations.up_statements("public"))
    end
  end

  describe "the chain never destroys CRM data" do
    test "no up or down statement matches DROP or TRUNCATE" do
      all =
        Migrations.up_statements() ++
          Migrations.down_statements("public", 0) ++
          Migrations.down_statements("public", 1)

      for stmt <- all do
        refute stmt =~ ~r/\bDROP TABLE\b|\bTRUNCATE\b/i,
               """
               A chain statement can destroy CRM data:

               #{stmt}

               up/1 adopts existing tables and down/1 only unstamps the version
               marker — neither may drop a table.
               """
      end
    end

    test "down to 0 removes the marker; down to a version restamps it" do
      assert Migrations.down_statements("public", 0) ==
               ["COMMENT ON TABLE public.phoenix_kit_crm_contacts IS NULL"]

      assert Migrations.down_statements("public", 1) ==
               ["COMMENT ON TABLE public.phoenix_kit_crm_contacts IS 'crm_schema:1'"]

      assert Migrations.down_statements("public", 2) ==
               ["COMMENT ON TABLE public.phoenix_kit_crm_contacts IS 'crm_schema:2'"]
    end
  end

  describe "up/1 is idempotent by construction" do
    test "every statement is guarded (IF NOT EXISTS / DO-block / COMMENT)" do
      for stmt <- Migrations.up_statements() do
        guarded? =
          stmt =~ "IF NOT EXISTS" or stmt =~ "DROP CONSTRAINT IF EXISTS" or
            stmt =~ "ON CONFLICT" or
            String.starts_with?(String.trim(stmt), "DO $$") or
            String.starts_with?(String.trim(stmt), "COMMENT ON TABLE")

        assert guarded?,
               """
               statement is not idempotent against an already-adopted table:

               #{stmt}
               """
      end
    end

    test "the version marker is stamped last, after every DDL statement it certifies" do
      statements = Migrations.up_statements()

      assert List.last(statements) ==
               "COMMENT ON TABLE public.phoenix_kit_crm_contacts IS 'crm_schema:11'"
    end

    test "the extension guard runs first, before any citext column is created" do
      assert List.first(Migrations.up_statements()) == "CREATE EXTENSION IF NOT EXISTS citext"
    end
  end

  describe "V01 creates core's exact object names (shape-identical adoption)" do
    test "all ten table names appear" do
      statements = Enum.join(Migrations.up_statements(), "\n")

      for table <- [
            "phoenix_kit_crm_role_settings",
            "phoenix_kit_crm_user_role_view",
            "phoenix_kit_crm_contacts",
            "phoenix_kit_crm_companies",
            "phoenix_kit_crm_company_memberships",
            "phoenix_kit_crm_interactions",
            "phoenix_kit_crm_interaction_parties",
            "phoenix_kit_crm_party_roles",
            "phoenix_kit_crm_lists",
            "phoenix_kit_crm_list_members"
          ] do
        assert statements =~ table, "V01 does not mention #{table}"
      end
    end

    test "the new company↔user link and its partial unique index are present" do
      statements = Enum.join(Migrations.up_statements(), "\n")

      assert statements =~
               "ALTER TABLE public.phoenix_kit_crm_companies ADD COLUMN IF NOT EXISTS user_uuid UUID REFERENCES public.phoenix_kit_users(uuid) ON DELETE SET NULL"

      assert statements =~ "idx_crm_companies_user_uuid"
      assert statements =~ "WHERE user_uuid IS NOT NULL"
    end
  end
end

defmodule PhoenixKitCRM.MigrationsIntegrationTest do
  @moduledoc """
  DB-backed effects of V01. `test_helper.exs` already applied the chain at
  boot (through a real `Ecto.Migrator` runner, against
  `PhoenixKitCRM.Test.SchemaMigration`) — the ten tables were either
  already there (adoption, the common case today) or got created fresh.
  These tests assert the effects that are NEW to this chain, not table
  creation.
  """

  use PhoenixKitCRM.DataCase

  alias PhoenixKitCRM.Migrations
  alias PhoenixKitCRM.Test.SchemaMigration

  describe "interactions.time_zone (V6: the zone a time was typed in)" do
    test "the column exists, nullable, varchar(64), and V6 is idempotent on replay" do
      %{rows: [[data_type, max_len, is_nullable]]} =
        Repo.query!("""
        SELECT data_type, character_maximum_length, is_nullable FROM information_schema.columns
        WHERE table_name = 'phoenix_kit_crm_interactions' AND column_name = 'time_zone'
        """)

      assert data_type == "character varying"
      assert max_len == 64
      assert is_nullable == "YES"

      assert Enum.any?(Migrations.up_statements(), &(&1 =~ "ADD COLUMN IF NOT EXISTS time_zone"))
    end
  end

  describe "interactions.project_uuid + duration_minutes (V8: a meeting on a project)" do
    test "both columns exist, nullable, and the partial index serves the project listing" do
      %{rows: rows} =
        Repo.query!("""
        SELECT column_name, data_type, is_nullable FROM information_schema.columns
        WHERE table_name = 'phoenix_kit_crm_interactions'
          AND column_name IN ('project_uuid', 'duration_minutes')
        ORDER BY column_name
        """)

      assert rows == [["duration_minutes", "integer", "YES"], ["project_uuid", "uuid", "YES"]]

      %{rows: [[indexdef]]} =
        Repo.query!("""
        SELECT indexdef FROM pg_indexes
        WHERE tablename = 'phoenix_kit_crm_interactions' AND indexname = 'idx_crm_interactions_project'
        """)

      assert indexdef =~ "project_uuid"
      assert indexdef =~ "WHERE"

      # No FK on purpose: the projects module is optional.
      %{rows: fks} =
        Repo.query!("""
        SELECT conname FROM pg_constraint c JOIN pg_class t ON t.oid = c.conrelid
        WHERE t.relname = 'phoenix_kit_crm_interactions' AND c.contype = 'f' AND conname ILIKE '%project%'
        """)

      assert fks == []
    end
  end

  describe "interactions.status + planned_at + location (V9: a plan is an interaction)" do
    test "the columns, the default every older row takes, the check and the partial index" do
      %{rows: rows} =
        Repo.query!("""
        SELECT column_name, is_nullable, column_default FROM information_schema.columns
        WHERE table_name = 'phoenix_kit_crm_interactions'
          AND column_name IN ('status', 'planned_at', 'location')
        ORDER BY column_name
        """)

      assert [
               ["location", "YES", nil],
               ["planned_at", "YES", nil],
               ["status", "NO", "'happened'" <> _]
             ] = rows

      %{rows: [[check]]} =
        Repo.query!("""
        SELECT pg_get_constraintdef(c.oid) FROM pg_constraint c
        WHERE c.conname = 'phoenix_kit_crm_interactions_status_check'
        """)

      for status <- ~w(planned happened cancelled), do: assert(check =~ status)

      %{rows: [[indexdef]]} =
        Repo.query!("""
        SELECT indexdef FROM pg_indexes
        WHERE tablename = 'phoenix_kit_crm_interactions' AND indexname = 'idx_crm_interactions_planned'
        """)

      assert indexdef =~ "WHERE"
      assert indexdef =~ "planned"
    end
  end

  describe "party_role_types (V10: the role vocabulary is data)" do
    test "the four built-in roles are seeded, in the overview's order, with no data override" do
      %{rows: rows} =
        Repo.query!("""
        SELECT key, builtin, status, data::text FROM phoenix_kit_crm_party_role_types
        WHERE builtin ORDER BY position
        """)

      assert [
               ["supplier", true, "active", "{}"],
               ["manufacturer", true, "active", "{}"],
               ["customer", true, "active", "{}"],
               ["partner", true, "active", "{}"]
             ] = rows
    end

    test "the role CHECK is gone and a RESTRICT FK to the types' key took its place" do
      assert %{rows: []} =
               Repo.query!(
                 "SELECT 1 FROM pg_constraint WHERE conname = 'phoenix_kit_crm_party_roles_role_check'"
               )

      %{rows: [[def_sql]]} =
        Repo.query!("""
        SELECT pg_get_constraintdef(oid) FROM pg_constraint
        WHERE conname = 'phoenix_kit_crm_party_roles_role_fkey'
        """)

      assert def_sql =~ "REFERENCES phoenix_kit_crm_party_role_types(key)"
      assert def_sql =~ "ON UPDATE RESTRICT"
      assert def_sql =~ "ON DELETE RESTRICT"
    end

    test "replaying the whole chain does not bring the CHECK back" do
      # up/1 replays every version; V04's CHECK would reject custom roles.
      for stmt <- Migrations.up_statements(), do: Repo.query!(stmt)

      assert %{rows: []} =
               Repo.query!(
                 "SELECT 1 FROM pg_constraint WHERE conname = 'phoenix_kit_crm_party_roles_role_check'"
               )

      assert %{rows: [[4]]} =
               Repo.query!(
                 "SELECT count(*)::int FROM phoenix_kit_crm_party_role_types WHERE builtin"
               )
    end
  end

  describe "V04's legacy client normalisation on a V10+ database" do
    test "replaying the chain leaves an admin-defined `client` role and its holders alone" do
      {:ok, _} = PhoenixKitCRM.PartyRoleTypes.ensure("client", name: "Client")
      {:ok, both} = PhoenixKitCRM.Companies.create_company(%{"name" => "Client and customer"})
      {:ok, only} = PhoenixKitCRM.Companies.create_company(%{"name" => "Client only"})
      {:ok, _} = PhoenixKitCRM.PartyRoles.grant_role(both, "client")
      {:ok, _} = PhoenixKitCRM.PartyRoles.grant_role(both, "customer")
      {:ok, _} = PhoenixKitCRM.PartyRoles.grant_role(only, "client")

      for stmt <- Migrations.up_statements(), do: Repo.query!(stmt)

      roles = fn company ->
        Repo.query!(
          "SELECT role FROM phoenix_kit_crm_party_roles WHERE roleable_uuid = $1 ORDER BY role",
          [Ecto.UUID.dump!(company.uuid)]
        ).rows
      end

      assert roles.(both) == [["client"], ["customer"]]
      assert roles.(only) == [["client"]]
    end
  end

  describe "companies.user_uuid (the new mirror link)" do
    test "the column exists, nullable, uuid" do
      %{rows: [[data_type, is_nullable]]} =
        Repo.query!("""
        SELECT data_type, is_nullable FROM information_schema.columns
        WHERE table_name = 'phoenix_kit_crm_companies' AND column_name = 'user_uuid'
        """)

      assert data_type == "uuid"
      assert is_nullable == "YES"
    end

    test "the FK targets phoenix_kit_users ON DELETE SET NULL" do
      %{rows: rows} =
        Repo.query!("""
        SELECT confdeltype, confrelid::regclass::text
        FROM pg_constraint c
        JOIN pg_class t ON t.oid = c.conrelid
        WHERE t.relname = 'phoenix_kit_crm_companies' AND c.contype = 'f'
        """)

      assert {"n", "phoenix_kit_users"} in Enum.map(rows, fn [type, target] -> {type, target} end),
             "expected an ON DELETE SET NULL (confdeltype='n') FK to phoenix_kit_users, got: #{inspect(rows)}"
    end

    test "the partial unique index exists" do
      %{rows: [[indexdef]]} =
        Repo.query!("""
        SELECT indexdef FROM pg_indexes
        WHERE tablename = 'phoenix_kit_crm_companies' AND indexname = 'idx_crm_companies_user_uuid'
        """)

      assert indexdef =~ "UNIQUE"
      assert indexdef =~ "user_uuid"
      assert indexdef =~ "WHERE"
    end
  end

  describe "migrated_version_runtime/1" do
    test "reads back 11 after the chain has applied" do
      assert Migrations.migrated_version_runtime(prefix: "public") == 11
    end

    @tag :needs_unreleased_core
    test "an unsafe prefix raises rather than reading as 0" do
      # The reader goes through core's `ModuleChain`, which validates the
      # prefix and raises. A 0 here would tell `mix phoenix_kit.update` that
      # the module is not installed, and it would write a migration whose
      # rollback drops the tables; a raise is reported as unreadable instead.
      assert_raise ArgumentError, ~r/invalid PhoenixKit schema prefix/, fn ->
        Migrations.migrated_version_runtime(prefix: "bad;drop")
      end
    end
  end

  describe "idempotency against the live database" do
    # `execute/1` needs a live migration runner process, so `up/1` cannot
    # be invoked bare in a test (confirmed empirically: it raises "could
    # not find migration runner process"). Re-running it for real is done
    # the same way `mix phoenix_kit.update` would on a second invocation —
    # through `Ecto.Migrator`, which recognizes the version is already
    # applied and skips re-execution rather than raising.
    test "re-running the chain's version through the migrator is a safe no-op" do
      result =
        Ecto.Migrator.up(
          Repo,
          SchemaMigration.migrator_version(),
          SchemaMigration,
          log: false
        )

      assert result in [:already_up, :ok]

      # And the effects are unchanged.
      assert Migrations.migrated_version_runtime(prefix: "public") == 11
    end
  end

  describe "V04 legacy normalisation" do
    test "normalises legacy client rows BEFORE adding the role CHECK" do
      statements = Migrations.up_statements()

      normalise_at =
        Enum.find_index(statements, &(&1 =~ "SET role = 'customer' WHERE role = 'client'"))

      check_at = Enum.find_index(statements, &(&1 =~ "phoenix_kit_crm_party_roles_role_check"))

      assert normalise_at, "V04 must normalise legacy 'client' rows"
      assert check_at, "V04 must add the role CHECK"

      # ADD CONSTRAINT validates existing rows: constrain before cleaning and
      # any install still holding a 0.2.x `client` row fails the migration.
      assert normalise_at < check_at
    end

    test "drops a legacy row whose party already holds customer, so the rename cannot collide" do
      statements = Migrations.up_statements()

      assert Enum.any?(statements, fn s ->
               s =~ "DELETE FROM" and s =~ "legacy.role = 'client'" and s =~ "'customer'"
             end)
    end

    test "adds the partial unique index that makes a dual-type active role impossible" do
      assert Enum.any?(Migrations.up_statements(), fn s ->
               s =~ "phoenix_kit_crm_party_roles_active_uniq" and s =~ "WHERE is_active"
             end)
    end
  end

  # From the 2026-08-21 external review. V04 rewrites live role data, so its
  # SQL is pinned by shape here — the suite has no pre-V04 fixture database to
  # run it against, and a statement-level assertion still catches the two ways
  # the original could destroy or abort.
  describe "V04 legacy normalisation — data-safety fixes" do
    test "the legacy DELETE never drops a live role for a merely dormant customer" do
      sql = Enum.join(Migrations.up_statements(), "\n")

      # The redundancy test must consider is_active. Without it, an ACTIVE
      # `client` is deleted because a long-revoked `customer` exists.
      assert sql =~ "current.is_active OR NOT legacy.is_active",
             "the client/customer DELETE must not ignore is_active"

      # And the mirror case: a dormant customer beside a live client has to go,
      # or the rename collides with the older unique index.
      assert sql =~ "dormant.role = 'customer'"
      assert sql =~ "NOT dormant.is_active"
    end

    test "active duplicates are deactivated before the partial unique index" do
      statements = Migrations.up_statements()

      dedupe = Enum.find_index(statements, &(&1 =~ "PARTITION BY roleable_uuid, role"))
      index = Enum.find_index(statements, &(&1 =~ "phoenix_kit_crm_party_roles_active_uniq"))

      assert dedupe, "V04 must deactivate cross-type active duplicates"
      assert index, "V04 must create the partial unique index"

      assert dedupe < index,
             "the dedupe has to run BEFORE the index, or CREATE UNIQUE INDEX aborts the migration"
    end

    test "the dedupe keeps the company side, matching the documented tiebreak" do
      sql = Enum.join(Migrations.up_statements(), "\n")
      assert sql =~ "(roleable_type = 'company') DESC"
    end
  end

  describe "V11 external references" do
    test "both tables get the two columns, the source CHECK and a partial unique index" do
      statements = Migrations.up_statements()

      for {table, index} <- [
            {"phoenix_kit_crm_companies", "idx_crm_companies_external_ref"},
            {"phoenix_kit_crm_contacts", "idx_crm_contacts_external_ref"}
          ] do
        assert "ALTER TABLE public.#{table} ADD COLUMN IF NOT EXISTS external_source varchar(50)" in statements

        assert "ALTER TABLE public.#{table} ADD COLUMN IF NOT EXISTS external_id varchar(255)" in statements

        check = Enum.find(statements, &(&1 =~ "#{table}_external_source_check"))
        assert check =~ "external_id IS NULL OR external_source IS NOT NULL"

        unique = Enum.find(statements, &(&1 =~ "CREATE UNIQUE INDEX IF NOT EXISTS #{index}"))
        assert unique =~ "(external_source, external_id)"
        assert unique =~ "WHERE external_id IS NOT NULL"
      end
    end
  end
end
