defmodule PhoenixKitCRM.SiblingTableTest do
  use ExUnit.Case, async: true

  import Ecto.Query

  alias Ecto.Adapters.SQL
  alias PhoenixKitCRM.SiblingTable
  alias PhoenixKitCRM.Test.Repo

  defp sql(query), do: query |> then(&SQL.to_sql(:all, Repo, &1)) |> elem(0)

  test "a string table gets the install's prefix; with none it stays bare" do
    query = from(s in "phoenix_kit_staff_people", select: s.uuid)

    assert sql(SiblingTable.prefixed(query, "app")) =~ ~s(FROM "app"."phoenix_kit_staff_people")
    assert sql(SiblingTable.prefixed(query, nil)) =~ ~s(FROM "phoenix_kit_staff_people")
  end

  test "an inner query keeps its prefix inside a subquery" do
    staff = SiblingTable.prefixed(from(s in "phoenix_kit_staff_people", select: s.uuid), "app")
    outer = from(c in "phoenix_kit_crm_contacts", where: c.uuid in subquery(staff), select: 1)

    assert sql(outer) =~ ~s("app"."phoenix_kit_staff_people")
  end

  test "qualified/2 names the table for to_regclass" do
    assert SiblingTable.qualified("phoenix_kit_staff_people", nil) == "phoenix_kit_staff_people"

    assert SiblingTable.qualified("phoenix_kit_staff_people", "app") ==
             ~s("app".phoenix_kit_staff_people)
  end
end
