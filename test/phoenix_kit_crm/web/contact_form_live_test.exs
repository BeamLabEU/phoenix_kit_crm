defmodule PhoenixKitCRM.Web.ContactFormLiveTest do
  use PhoenixKitCRM.LiveCase

  alias PhoenixKitCRM.Contacts

  setup %{conn: conn} do
    scope = fake_scope()
    {:ok, conn: put_test_scope(conn, scope), scope: scope}
  end

  test "renders the new contact form", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/en/admin/crm/contacts/new")
    assert html =~ "Name"
  end

  # "— none —" read as if there were no companies (boss, 2026-09-19).
  # LiveView recovers a form's input after a reconnect only when the form
  # has an id beside its phx-change.
  test "the form carries the id LiveView recovers it by", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/new")
    assert has_element?(view, "form#contact-form[phx-change=validate]")
  end

  test "the company select's default says the company is not set", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/new")

    assert view |> element("#contact-company option[value='']") |> render() =~
             "— Company not set —"

    for {locale, text} <- [
          {"et", "— Ettevõte määramata —"},
          {"ru", "— Компания не указана —"},
          {"uk", "— Компанію не вказано —"}
        ] do
      assert Gettext.with_locale(PhoenixKitCRM.Gettext, locale, fn ->
               Gettext.gettext(PhoenixKitCRM.Gettext, "— Company not set —")
             end) == text
    end
  end

  test "the way back is the chrome breadcrumb (page_section), not an in-body header",
       %{conn: conn} do
    {:ok, view, html} = live(conn, "/en/admin/crm/contacts/new")

    assert has_element?(view, "#test-page-section[href='#{admin()}/crm']", "CRM")
    assert has_element?(view, "#test-page-crumbs a[href='#{admin()}/crm/contacts']", "Contacts")
    assert has_element?(view, "#test-page-title", "New contact")
    refute html =~ "<h1"
    refute html =~ "<header"
  end

  test "creating a contact persists it and logs crm.contact_created with the actor",
       %{conn: conn, scope: scope} do
    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/new")

    view
    |> form("form", contact: %{name: "New Person", email: "new@example.com"})
    |> render_submit()

    assert [contact] = Enum.filter(Contacts.list_contacts(), &(&1.name == "New Person"))

    assert_activity_logged("crm.contact_created",
      resource_uuid: contact.uuid,
      actor_uuid: scope.user.uuid
    )
  end

  # The contact half of V11: the company form's test has a twin here, because
  # the two forms and the two pages carry their own copies of the markup.
  test "the external reference is edited on the form and shown on the contact page",
       %{conn: conn} do
    {:ok, view, html} = live(conn, "/en/admin/crm/contacts/new")
    assert html =~ "External reference"

    view
    |> form("form",
      contact: %{name: "Mari Maasikas", external_source: "Lab2", external_id: "42"}
    )
    |> render_submit()

    contact = Contacts.get_contact_by_external_ref("lab2", "42")
    assert contact.name == "Mari Maasikas"

    {:ok, _show, html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}")
    assert html =~ "lab2: 42"

    # A second contact with the same pair is refused on the form.
    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/new")

    html =
      view
      |> form("form", contact: %{name: "Copy", external_source: "lab2", external_id: "42"})
      |> render_submit()

    assert html =~ "already used by another record from this source"
    assert Enum.count(Contacts.list_contacts(), &(&1.external_id == "42")) == 1

    # An id without its source is said on the form, not raised by the CHECK.
    html =
      view
      |> form("form", contact: %{name: "No source", external_source: "", external_id: "43"})
      |> render_submit()

    assert html =~ "can&#39;t be blank when an external id is set"
    assert Contacts.get_contact_by_external_ref("lab2", "43") == nil
  end

  test "submitting a blank name re-renders with a validation error", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/new")

    html = view |> form("form", contact: %{name: ""}) |> render_submit()

    assert html =~ "can&#39;t be blank" or html =~ "can't be blank"
    assert Contacts.list_contacts() == []
  end

  test "editing a contact updates it", %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Original Name"})

    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}/edit")

    view |> form("form", contact: %{name: "Renamed"}) |> render_submit()

    assert Contacts.get_contact(contact.uuid).name == "Renamed"
  end

  # `metadata` is server-owned (the avatar pointer, the trash stash, import
  # provenance); a crafted form param must neither set nor replace it.
  test "a crafted metadata param on save is ignored", %{conn: conn} do
    {:ok, contact} =
      Contacts.create_contact(%{
        "name" => "Kept Kim",
        "metadata" => %{"import_company" => "Acme"}
      })

    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}/edit")

    view
    |> element("form#contact-form")
    |> render_submit(%{
      "contact" => %{"name" => "Kept Kim", "metadata" => %{"avatar_uuid" => Ecto.UUID.generate()}}
    })

    assert Contacts.get_contact(contact.uuid).metadata == %{"import_company" => "Acme"}
  end

  test "a trashed contact's edit page sends the admin to the contact instead", %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Binned", "status" => "inactive"})
    {:ok, _} = Contacts.trash_contact(contact)

    assert {:error, {:live_redirect, %{to: to, flash: flash}}} =
             live(conn, "/en/admin/crm/contacts/#{contact.uuid}/edit")

    assert to =~ "/crm/contacts/#{contact.uuid}"
    refute to =~ "/edit"
    assert flash["error"] =~ "Restore"
    # Nothing restored it behind restore_contact/1's back.
    assert Contacts.get_contact(contact.uuid).status == "trashed"
  end

  test "saving a member of a trashed company keeps the membership", %{conn: conn} do
    {:ok, company} = PhoenixKitCRM.Companies.create_company(%{"name" => "Binned Inc"})
    {:ok, contact} = Contacts.create_contact(%{"name" => "Maria"})
    {:ok, _} = Contacts.set_primary_company(contact, company.uuid, "Buyer", "Sales")
    {:ok, _} = PhoenixKitCRM.Companies.trash_company(company)

    {:ok, view, html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}/edit")
    assert html =~ "Binned Inc (in trash)"

    view |> form("#contact-form", contact: %{phone: "555"}) |> render_submit()

    membership = Contacts.get_contact(contact.uuid) |> Contacts.primary_membership()
    assert membership.company_uuid == company.uuid
    assert membership.role_in_company == "Buyer"
  end

  describe "new contact — company preselected from the company page" do
    test "?company_uuid= preselects that company", %{conn: conn} do
      {:ok, company} = PhoenixKitCRM.Companies.create_company(%{"name" => "Initech"})

      {:ok, view, html} = live(conn, "/en/admin/crm/contacts/new?company_uuid=#{company.uuid}")

      assert html =~
               ~r{<option[^>]*value="#{company.uuid}"[^>]*selected|<option[^>]*selected[^>]*value="#{company.uuid}"}

      assert :sys.get_state(view.pid).socket.assigns.company_uuid == company.uuid
    end

    test "an unknown company uuid leaves the field empty", %{conn: conn} do
      {:ok, view, _html} =
        live(conn, "/en/admin/crm/contacts/new?company_uuid=#{Ecto.UUID.generate()}")

      assert :sys.get_state(view.pid).socket.assigns.company_uuid == nil
    end
  end

  describe "locale" do
    test "creating a contact with a locale persists it", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/new")

      view
      |> form("form", contact: %{name: "New Person", email: "new@example.com", locale: "de-DE"})
      |> render_submit()

      assert [contact] = Enum.filter(Contacts.list_contacts(), &(&1.name == "New Person"))
      assert contact.locale == "de-DE"
    end

    test "editing a contact's locale updates it, and the current value is pre-filled",
         %{conn: conn} do
      {:ok, contact} = Contacts.create_contact(%{"name" => "Has Locale", "locale" => "en"})

      {:ok, view, html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}/edit")
      assert html =~ ~s(value="en")

      view |> form("form", contact: %{locale: "fr"}) |> render_submit()

      assert Contacts.get_contact(contact.uuid).locale == "fr"
    end

    test "an invalid locale format re-renders with a validation error", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/new")

      html =
        view
        |> form("form", contact: %{name: "Bad Locale", locale: "not a locale!"})
        |> render_submit()

      assert html =~ "must be a valid locale format"
      assert Contacts.list_contacts() == []
    end
  end
end
