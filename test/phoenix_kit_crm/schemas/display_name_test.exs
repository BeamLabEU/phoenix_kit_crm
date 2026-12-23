defmodule PhoenixKitCRM.Schemas.DisplayNameTest do
  @moduledoc """
  A company or contact with no usable name reads "Untitled" everywhere, the
  same word core's edit-page heading (`PhoenixKitWeb.PageHeading`) shows, and
  a whitespace-only name counts as blank.
  """

  use ExUnit.Case, async: true

  alias PhoenixKitCRM.Schemas.{Company, Contact}

  # The placeholder is core's translated "Untitled"; pin the locale so the
  # English assertions hold whatever a previous test left in the process.
  setup do
    Gettext.put_locale(PhoenixKitWeb.Gettext, "en")
    :ok
  end

  describe "Company.display_name/1" do
    test "is the trimmed name" do
      assert Company.display_name(%Company{name: "  Acme  "}) == "Acme"
    end

    test "is Untitled for a nil, empty or whitespace-only name" do
      for name <- [nil, "", "   "] do
        assert Company.display_name(%Company{name: name}) == "Untitled"
      end
    end

    test "matches the edit page's heading" do
      assert Company.display_name(%Company{name: " "}) ==
               PhoenixKitWeb.PageHeading.display_name(" ")
    end
  end

  describe "Contact.display_name/1" do
    test "is the trimmed name, then the email" do
      assert Contact.display_name(%Contact{name: " Ann ", email: "a@x.test"}) == "Ann"
      assert Contact.display_name(%Contact{name: "  ", email: " a@x.test "}) == "a@x.test"
    end

    test "is Untitled when neither name nor email is usable" do
      assert Contact.display_name(%Contact{name: " ", email: ""}) == "Untitled"
      assert Contact.display_name(%Contact{name: nil, email: nil}) == "Untitled"
    end
  end
end
