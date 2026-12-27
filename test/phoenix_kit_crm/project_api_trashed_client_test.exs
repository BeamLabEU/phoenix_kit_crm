defmodule PhoenixKitCRM.ProjectApiTrashedClientTest do
  @moduledoc """
  `ProjectApi.create/2` with a client company set on the project. The
  projects module is absent from this suite, so a stand-in
  `PhoenixKitProjects.Extensions.config/2` answers the Client extension's
  config for the projects this module registers, and `%{}` (no client, the
  same as no projects module) for every other.
  """

  use PhoenixKitCRM.DataCase, async: false

  alias PhoenixKitCRM.{Companies, ProjectApi}

  setup_all do
    refute Code.ensure_loaded?(PhoenixKitProjects.Extensions)

    Code.compile_quoted(
      quote do
        defmodule PhoenixKitProjects.Extensions do
          def config(%{uuid: uuid}, "crm_client"),
            do: :persistent_term.get({:crm_test_client, uuid}, %{})
        end
      end
    )

    on_exit(fn ->
      :code.purge(PhoenixKitProjects.Extensions)
      :code.delete(PhoenixKitProjects.Extensions)
    end)

    :ok
  end

  defp ctx(company) do
    project_uuid = Ecto.UUID.generate()
    :persistent_term.put({:crm_test_client, project_uuid}, %{"company_uuid" => company.uuid})
    on_exit(fn -> :persistent_term.erase({:crm_test_client, project_uuid}) end)

    %{
      project: %{uuid: project_uuid},
      key: %{uuid: Ecto.UUID.generate()},
      user_uuid: nil,
      actor: %{kind: "ai_agent", uuid: Ecto.UUID.generate()}
    }
  end

  test "a live client company anchors the new interaction" do
    {:ok, company} = Companies.create_company(%{"name" => "Live client"})

    assert {:ok, %{interaction: %{uuid: _}}, 201} =
             ProjectApi.create(ctx(company), %{"subject" => "Call", "type" => "call"})
  end

  test "a trashed client company is refused, since no read could show the row" do
    {:ok, company} = Companies.create_company(%{"name" => "Trashed client"})
    {:ok, _} = Companies.trash_company(company)

    assert {:error, {409, "no_client", msg, nil}} =
             ProjectApi.create(ctx(company), %{"subject" => "Call", "type" => "call"})

    assert msg =~ "trash"
  end
end
