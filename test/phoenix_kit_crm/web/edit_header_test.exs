defmodule PhoenixKitCRM.Web.EditHeaderTest do
  @moduledoc """
  Both headers of an edit page — on a core that renders `page_heading` and on
  one that does not — whichever core this suite runs against. The LiveView
  tests of the four forms see only the branch `EditHeader.supported?/0` picks.
  """
  use ExUnit.Case, async: true

  alias PhoenixKitCRM.Web.EditHeader

  @crumbs [%{label: "Companies", path: "/admin/crm/companies"}]
  @path "/admin/crm/companies/abc"

  describe "on a core with page_heading" do
    test "the heading is the name, linked; the tab says Edit <name>; the trail stops at the list" do
      assert EditHeader.assigns("Initech", @crumbs, @path, true) == [
               page_title: "Edit Initech",
               page_heading: "Initech",
               page_heading_path: @path,
               page_crumbs: @crumbs
             ]
    end

    test "a record with no page of its own gets a heading without a link" do
      assert EditHeader.assigns("Carrier", @crumbs, nil, true)[:page_heading] == "Carrier"
      assert EditHeader.assigns("Carrier", @crumbs, nil, true)[:page_heading_path] == nil
    end
  end

  describe "on a core without page_heading" do
    # The layout ignores `page_heading` there, and Cancel goes to the list: the
    # record crumb is the page's only link to the record.
    test "the record stays the last crumb, linked, and the title is Edit" do
      assert EditHeader.assigns("Initech", @crumbs, @path, false) == [
               page_title: "Edit",
               page_heading: nil,
               page_heading_path: nil,
               page_crumbs: @crumbs ++ [%{label: "Initech", path: @path}]
             ]
    end

    test "a record with no page of its own has no crumb to keep: the title names it" do
      assert EditHeader.assigns("Carrier", @crumbs, nil, false) == [
               page_title: "Edit Carrier",
               page_heading: nil,
               page_heading_path: nil,
               page_crumbs: @crumbs
             ]
    end
  end

  describe "display_name/1" do
    test "is trimmed, and Untitled when blank" do
      assert EditHeader.display_name("  Initech ") == "Initech"
      assert EditHeader.display_name("   ") == "Untitled"
      assert EditHeader.display_name(nil) == "Untitled"
    end

    test "takes the first candidate that is not blank (a contact's name, then its email)" do
      assert EditHeader.display_name([nil, " ", "grace@example.com"]) == "grace@example.com"
      assert EditHeader.display_name(["Grace Hopper", "grace@example.com"]) == "Grace Hopper"
      assert EditHeader.display_name([nil, ""]) == "Untitled"
    end

    test "Untitled and Edit <name> are translated in et and ru" do
      for {locale, untitled, edit} <- [
            {"et", "Nimetu", "Muuda Initech"},
            {"ru", "Без названия", "Изменить Initech"}
          ] do
        Gettext.with_locale(PhoenixKitCRM.Gettext, locale, fn ->
          assert EditHeader.display_name(nil) == untitled
          assert EditHeader.assigns("Initech", [], nil, true)[:page_title] == edit
        end)
      end
    end
  end

  test "supported?/0 follows the core this suite is compiled against" do
    assert EditHeader.supported?() == Code.ensure_loaded?(PhoenixKitWeb.PageHeading)
  end
end
