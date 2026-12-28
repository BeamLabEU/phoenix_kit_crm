defmodule PhoenixKitCRM.SidebarBootstrap do
  @moduledoc """
  Registers CRM role subtabs into `PhoenixKit.Dashboard.Registry` under the
  namespace `:phoenix_kit_crm_roles`.

  Invoked:

    * At boot via the `c:PhoenixKit.Module.children/0` callback as a one-shot `Task`
      (`restart: :temporary`).
    * After every `PhoenixKitCRM.RoleSettings.set_enabled/2` call, through
      `PhoenixKitCRM.refresh_sidebar/0`.
    * When the module is switched on (`PhoenixKitCRM.enable_system/0`, the
      same way): the boot run does nothing while it is off.

  ## Known limitation

  `PhoenixKit.Dashboard.Registry.load_admin_defaults/0` wipes
  runtime-registered namespaces, including `:phoenix_kit_crm_roles`. If the
  host app ever invokes it at runtime, CRM role subtabs will disappear
  until the next `set_enabled/2` call or application restart. This is an
  accepted trade-off for avoiding a persistent watcher GenServer.
  """

  require Logger

  alias PhoenixKit.Dashboard.{Registry, Tab}
  alias PhoenixKit.Users.Roles
  alias PhoenixKit.Utils.Multilang
  alias PhoenixKitCRM.RoleSettings

  @doc """
  Registers CRM role tabs into the Dashboard Registry.

  No-op when the CRM module is disabled. Swallows errors/exits if the
  Registry is not yet started (e.g. during tests or boot race).
  """
  @spec run() :: :ok
  def run do
    if PhoenixKitCRM.enabled?() do
      try do
        tabs =
          RoleSettings.list_enabled()
          |> Enum.map(&role_tab/1)

        Registry.register(:phoenix_kit_crm_roles, tabs)
        :ok
      rescue
        e ->
          Logger.warning("[PhoenixKitCRM] SidebarBootstrap rescue: #{Exception.message(e)}")

          :ok
      catch
        :exit, reason ->
          Logger.warning("[PhoenixKitCRM] SidebarBootstrap exit: #{inspect(reason)}")

          :ok
      end
    else
      :ok
    end
  end

  @doc false
  # Public for the test that pins the tab's permission (the registry is not
  # running in the suite).
  def role_tab(role) do
    %Tab{
      id: :"crm_role_#{role.uuid}",
      # A tab label is one plain string for every viewer, so it is the role's
      # label in the primary language (core's `name` is a fixed key since
      # 3.5.0). A label edited on core's Roles page shows here on the next
      # `PhoenixKitCRM.refresh_sidebar/0` or restart.
      label: Roles.display_name(role, Multilang.primary_language()),
      path: "/admin/crm/role/#{role.uuid}",
      priority: 660,
      level: :admin,
      # A role page lists every holder of the role with their email — the
      # settings sub-key, the same one that chooses which roles get a page.
      permission: PhoenixKitCRM.settings_permission(),
      parent: :admin_crm,
      live_view: {PhoenixKitCRM.Web.RoleView, :index}
    }
  end
end
