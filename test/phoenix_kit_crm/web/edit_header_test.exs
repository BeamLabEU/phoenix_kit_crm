defmodule PhoenixKitCRM.Web.EditHeaderTest do
  @moduledoc """
  The header assigns of an edit page. The LiveView tests of the four forms
  check what the layout renders from them.
  """
  use ExUnit.Case, async: true

  alias PhoenixKitCRM.Web.EditHeader

  @crumbs [%{label: "Companies", path: "/admin/crm/companies"}]
  @path "/admin/crm/companies/abc"

  defp assigns_for(name, path) do
    %Phoenix.LiveView.Socket{}
    |> EditHeader.assign_edit(name, @crumbs, path)
    |> Map.fetch!(:assigns)
    |> Map.take([:page_title, :page_heading, :page_heading_path, :page_crumbs])
  end

  test "the heading is the name, linked; the tab says Edit <name>; the trail stops at the list" do
    assert assigns_for("Initech", @path) == %{
             page_title: "Edit Initech",
             page_heading: "Initech",
             page_heading_path: @path,
             page_crumbs: @crumbs
           }
  end

  test "a record with no page of its own gets a heading without a link" do
    assert %{page_heading: "Carrier", page_heading_path: nil} = assigns_for("Carrier", nil)
  end

  test "the first non-blank candidate names the page, and Untitled when none does" do
    assert %{page_heading: "grace@example.com"} =
             assigns_for([nil, " ", "grace@example.com"], nil)

    assert %{page_heading: "Grace Hopper"} = assigns_for([" Grace Hopper ", "g@x.io"], nil)
    assert %{page_heading: "Untitled", page_title: "Edit Untitled"} = assigns_for([nil, ""], nil)
    assert %{page_heading: "Untitled"} = assigns_for(nil, nil)
  end

  describe "pick_name/1" do
    test "trims, skips blanks, and answers nil when nothing is left" do
      assert EditHeader.pick_name("  Initech ") == "Initech"
      assert EditHeader.pick_name("   ") == nil
      assert EditHeader.pick_name(nil) == nil
      assert EditHeader.pick_name([nil, " ", "grace@example.com"]) == "grace@example.com"
      assert EditHeader.pick_name([nil, ""]) == nil
    end
  end
end
