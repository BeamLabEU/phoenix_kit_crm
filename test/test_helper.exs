# When `mix test` runs in a non-test env (e.g. default dev env in this repo),
# the test/support compiled modules live in _build/test/ebin which is not on
# the code path. Add it explicitly so TestRepo and DataCase are loadable.
test_support_ebin =
  Path.join([File.cwd!(), "_build", "test", "lib", "phoenix_kit_crm", "ebin"])

if File.dir?(test_support_ebin) do
  :code.add_patha(to_charlist(test_support_ebin))
end

alias PhoenixKitCRM.Test.LiveDatabaseGuard
alias PhoenixKitCRM.Test.Repo, as: TestRepo
alias PhoenixKitCRM.Test.SchemaOwnerGuard

db_config = Application.get_env(:phoenix_kit_crm, TestRepo, [])
db_name = db_config[:database] || "phoenix_kit_crm_test"

# S014: refuse before anything else touches the database — see
# PhoenixKitCRM.Test.LiveDatabaseGuard's moduledoc for why this exists
# alongside (not instead of) SchemaOwnerGuard and the external `pk-test`
# wrapper.
LiveDatabaseGuard.check!(db_name)

# One classified connection attempt, with the repo's OWN credentials and
# transport, before anything starts the pool.
#
# This replaces a `psql -lqt` listing. That check asked the wrong question:
# it ran as the shell's user over a unix socket, so it reported "the
# database is there" and said nothing about whether the CONFIGURED role
# could reach it over TCP. When it could not, the answer arrived minutes
# later as a pool checkout timeout that reads like a flaky test.
db_check =
  case PhoenixKit.TestSupport.PostgresPreflight.check(db_config) do
    :ok ->
      :exists

    {:error, _reason, message} ->
      IO.puts(:stderr, "\n" <> message)
      :not_found
  end

repo_available =
  if db_check == :not_found do
    IO.puts("""
    \n  Cannot reach test database "#{db_name}" — integration tests excluded.
       The reason is printed above.
    """)

    false
  else
    try do
      {:ok, _} = TestRepo.start_link()

      # I067: PGDATABASE (opted into below, not the default) can point at a
      # database another package's Ecto.Migrator already owns. Check the
      # schema_migrations owner marker before trusting this DB with any
      # migration — see PhoenixKitCRM.Test.SchemaOwnerGuard.
      SchemaOwnerGuard.check!(&TestRepo.query!/1)

      TestRepo.query!("CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\"")

      TestRepo.query!("""
      CREATE OR REPLACE FUNCTION uuid_generate_v7()
      RETURNS uuid AS $$
      DECLARE
        unix_ts_ms bytea;
        uuid_bytes bytea;
      BEGIN
        unix_ts_ms := substring(int8send(floor(extract(epoch FROM clock_timestamp()) * 1000)::bigint) FROM 3);
        uuid_bytes := unix_ts_ms || gen_random_bytes(10);
        uuid_bytes := set_byte(uuid_bytes, 6, (get_byte(uuid_bytes, 6) & 15) | 112);
        uuid_bytes := set_byte(uuid_bytes, 8, (get_byte(uuid_bytes, 8) & 63) | 128);
        RETURN encode(uuid_bytes, 'hex')::uuid;
      END;
      $$ LANGUAGE plpgsql VOLATILE;
      """)

      # Apply core's versioned migrations so the integration suite has core's
      # schema. The CRM tables are this module's own chain, applied next.
      # Without either, the test DB is empty and the first INSERT fails.
      PhoenixKit.Migration.ensure_current(TestRepo, log: false)

      # The module-owned chain builds the phoenix_kit_crm_* tables (V1 also
      # adds companies.user_uuid), version-keyed so a bump re-applies — the
      # document_creator pattern. Every statement is `IF NOT EXISTS` or guarded,
      # so a replay against a database that already has the tables changes nothing.
      #
      # See `PhoenixKitCRM.Test.SchemaMigration.migrator_version/0` for why
      # this is not simply `PhoenixKitCRM.Migrations.current_version()` —
      # small integers collide with unrelated chains on this shared DB.
      Ecto.Migrator.run(
        TestRepo,
        [
          {PhoenixKitCRM.Test.SchemaMigration.migrator_version(),
           PhoenixKitCRM.Test.SchemaMigration}
        ],
        :up,
        all: true,
        log: false
      )

      # Migrations for this run succeeded — stamp ownership so a future run
      # against this same DB (still opted in via PGDATABASE) can tell it's
      # ours vs. having been silently repurposed by another package.
      SchemaOwnerGuard.stamp!(&TestRepo.query!/1)

      Ecto.Adapters.SQL.Sandbox.mode(TestRepo, :manual)
      true
    rescue
      e in SchemaOwnerGuard.OwnerMismatch ->
        reraise e, __STACKTRACE__

      e ->
        IO.puts("""
        \n  Could not connect to test database — integration tests excluded.
           Error: #{Exception.message(e)}
        """)

        false
    catch
      :exit, reason ->
        IO.puts("""
        \n  Could not connect to test database — integration tests excluded.
           Error: #{inspect(reason)}
        """)

        false
    end
  end

Application.put_env(:phoenix_kit_crm, :test_repo_available, repo_available)

{:ok, _pid} = PhoenixKit.PubSub.Manager.start_link([])
{:ok, _pid} = PhoenixKit.ModuleRegistry.start_link([])

# Auth.register_user/2 (the Companies/Contacts mirror contexts' user-creation
# path) checks the registration rate limit before inserting, which needs its
# ETS table live — normally started by PhoenixKit.Supervisor, which this
# test suite never boots. Without this, any test that actually registers a
# user (rather than inlining a %User{} struct) crashes with "the table
# identifier does not refer to an existing ETS table" the first time it
# calls Auth.register_user/2.
case PhoenixKit.Users.RateLimiter.Backend.start_link([]) do
  {:ok, _pid} -> :ok
  {:error, {:already_started, _pid}} -> :ok
end

# Force PhoenixKit's URL prefix to "/" so Paths.*/Routes.path produce URLs the
# test router can match. Admin paths always get the default locale ("en") prefix,
# so the test router scope is `/en/admin/crm`.
:persistent_term.put({PhoenixKit.Config, :url_prefix}, "/")

# The ImportSuppliersFromCatalogue integration tests additionally need the
# ecommerce catalogue table (phoenix_kit_cat_suppliers) with the
# crm_company_uuid backfill column. The test DB only carries core's own
# migrations plus this module's chain, so probe for it and exclude the tag
# when absent — same pattern as the :integration exclusion above.
catalogue_available =
  repo_available and
    try do
      # The sandbox is already in :manual mode at this point (see above) — a
      # query here has no checked-out connection unless we take one
      # ourselves, or this always lands in the rescue/catch below regardless
      # of what the schema actually looks like.
      owner = Ecto.Adapters.SQL.Sandbox.start_owner!(TestRepo, shared: false)

      try do
        %{rows: [[v]]} =
          TestRepo.query!(
            "SELECT EXISTS (SELECT 1 FROM information_schema.columns " <>
              "WHERE table_name = 'phoenix_kit_cat_suppliers' " <>
              "AND column_name = 'crm_company_uuid')"
          )

        v
      after
        Ecto.Adapters.SQL.Sandbox.stop_owner(owner)
      end
    rescue
      _ -> false
    catch
      :exit, _ -> false
    end

if repo_available and not catalogue_available do
  IO.puts("""
  \n  cat_suppliers/crm_company_uuid absent in the test DB —
     ImportSuppliersFromCatalogue integration tests excluded.
  """)
end

exclude =
  [
    if(!repo_available, do: :integration),
    if(!catalogue_available, do: :requires_catalogue)
  ]
  |> Enum.reject(&is_nil/1)

# Tests for behaviour that exists in local core but not in the released pin.
# They fail against Hex because the feature isn't there yet, so the default
# run skips them:
#
#     PHOENIX_KIT_PATH=../phoenix_kit mix test --include needs_unreleased_core
#
# Currently: core's long time-ago style (`<.time_ago style="long">`). Delete
# each from the tests and this line once the pin catches up, and write the
# attribute plainly again in `EventsComponent` (it is spread there so that core
# 3.15.0 compiles it without a warning).
exclude = exclude ++ [:needs_unreleased_core]

# Start the test Endpoint so Phoenix.LiveViewTest can drive the CRM LiveViews via
# `live/2`. Runs with `server: false` (no port). Only when the LiveView tests will
# actually run (the DB is up), since they're tagged :integration.
if repo_available do
  # Phoenix.LiveViewTest's file_input/render_upload joins a real Phoenix
  # Channel under the hood to track upload progress, which needs the
  # endpoint's own :pubsub_server running (independent of PhoenixKit's
  # internal PubSub.Manager, which is unrelated).
  {:ok, _} = Phoenix.PubSub.Supervisor.start_link(name: PhoenixKitCRM.Test.PubSub)
  {:ok, _} = PhoenixKitCRM.Test.Endpoint.start_link()
end

# Quiet the expected "Failed to query setting …" OwnershipError noise: background
# processes (module registry / locale resolution) occasionally query settings
# without a sandbox connection during tests. Core handles these gracefully
# (returns the default); they're log spam, not failures.
:logger.add_primary_filter(
  :phoenix_kit_crm_drop_settings_noise,
  {fn log_event, _extra ->
     msg =
       case log_event do
         %{msg: {:string, m}} ->
           IO.iodata_to_binary(m)

         %{msg: {fmt, args}} when is_list(fmt) ->
           fmt |> :io_lib.format(args) |> IO.iodata_to_binary()

         _ ->
           ""
       end

     if String.contains?(msg, "Failed to query"), do: :stop, else: :ignore
   end, []}
)

ExUnit.start(exclude: exclude)
