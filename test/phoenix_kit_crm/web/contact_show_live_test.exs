defmodule PhoenixKitCRM.Web.ContactShowLiveTest do
  use PhoenixKitCRM.LiveCase

  alias PhoenixKit.Modules.Storage
  alias PhoenixKit.Users.Auth
  alias PhoenixKitCRM.{Attachments, Contacts, Interactions}

  defmodule OrdersBridge do
    def orders_for_contact(_contact) do
      [%{number: 4711, path: "/host/orders/1", inserted_at: ~U[2026-01-02 03:04:05Z]}]
    end
  end

  defmodule RaisingBridge do
    def orders_for_contact(_contact), do: raise("boom")
  end

  defmodule ExitingBridge do
    def orders_for_contact(_contact), do: exit({:timeout, {GenServer, :call, [:orders]}})
  end

  defmodule MalformedBridge do
    def orders_for_contact(_contact) do
      [
        %{number: 1, path: "/host/orders/ok", inserted_at: ~N[2026-02-03 04:05:06]},
        %{number: 2, path: nil, inserted_at: ~U[2026-01-02 03:04:05Z]},
        %{number: 3, path: "/host/orders/3"},
        "not a row"
      ]
    end
  end

  defmodule NotAListBridge do
    def orders_for_contact(_contact), do: %{number: 1}
  end

  defp put_bridge(mod) do
    previous = Application.get_env(:phoenix_kit_crm, :orders_bridge)
    Application.put_env(:phoenix_kit_crm, :orders_bridge, mod)

    on_exit(fn ->
      if previous,
        do: Application.put_env(:phoenix_kit_crm, :orders_bridge, previous),
        else: Application.delete_env(:phoenix_kit_crm, :orders_bridge)
    end)
  end

  setup %{conn: conn} do
    {:ok, conn: put_test_scope(conn, fake_scope())}
  end

  # The Files tab rolls up files attached to the contact's interactions and
  # was loaded once; an interaction added or deleted elsewhere changed the
  # list and its count without the tab noticing.
  test "the Files tab's interaction roll-up follows interactions changed elsewhere",
       %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Anna Files"})

    {:ok, view, html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}?tab=files")
    refute html =~ "Attached to interactions"

    # An interaction with an attachment, created from the contact's other
    # session: the folder + file rows core's Storage would write.
    {:ok, interaction} =
      Interactions.create_interaction(%{
        "contact_uuid" => contact.uuid,
        "interaction_type" => "note",
        "subject" => "Sent the quote",
        "occurred_at" => DateTime.utc_now() |> DateTime.truncate(:second)
      })

    {:ok, uploader} =
      Auth.register_user(%{
        "email" => "uploader-#{System.unique_integer([:positive])}@example.test",
        "password" => "Sup3rSecret!24"
      })

    {:ok, folder} =
      Storage.create_folder(%{"name" => Attachments.interaction_folder_name(interaction.uuid)})

    {:ok, _file} =
      Storage.create_file(%{
        "original_file_name" => "quote.pdf",
        "file_name" => "quote.pdf",
        "mime_type" => "application/pdf",
        "file_type" => "document",
        "ext" => "pdf",
        "file_checksum" => "abc",
        "user_file_checksum" => "abc",
        "size" => 12,
        "status" => "active",
        "user_uuid" => uploader.uuid,
        "folder_uuid" => folder.uuid
      })

    # The interaction broadcast (create fires it) is what reaches the page.
    PhoenixKitCRM.PubSub.broadcast_interaction(:interaction_created, interaction)

    # The parent queues send_update while handling the broadcast. The first
    # render synchronizes with the parent; the next observes that update.
    render(view)
    html = render(view)
    assert html =~ "Attached to interactions"
    assert html =~ "quote.pdf"
  end

  test "a company-anchored interaction spilling in via party is read-only on the contact page",
       %{conn: conn} do
    {:ok, company} = PhoenixKitCRM.Companies.create_company(%{"name" => "Anchor Co"})
    {:ok, anna} = Contacts.create_contact(%{"name" => "Party Anna"})

    {:ok, spilled} =
      Interactions.create_interaction(
        %{
          "company_uuid" => company.uuid,
          "interaction_type" => "meeting",
          "subject" => "Site visit at Anchor Co",
          "occurred_at" => DateTime.utc_now() |> DateTime.truncate(:second)
        },
        [%{raw_name: "Party Anna", contact_uuid: anna.uuid}]
      )

    {:ok, view, html} =
      live(conn, "/en/admin/crm/contacts/#{anna.uuid}?tab=interactions")

    # The row shows, names its company anchor, and offers no delete — it is
    # managed from the company's page.
    assert html =~ "Site visit at Anchor Co"
    assert has_element?(view, ~s{a[href="#{admin()}/crm/companies/#{company.uuid}"]}, "Anchor Co")

    refute has_element?(
             view,
             ~s{button[phx-click=delete_interaction][phx-value-uuid="#{spilled.uuid}"]}
           )

    # And a forged delete event is refused by the handler's ownership gate.
    view
    |> with_target("#crm-interactions-#{anna.uuid}")
    |> render_click("delete_interaction", %{"uuid" => spilled.uuid})

    assert Interactions.get_interaction(spilled.uuid)
  end

  # Newest-first feed, one row per minute going back from now.
  defp log_interactions(contact, n, prefix) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    for k <- 1..n do
      {:ok, i} =
        Interactions.create_interaction(%{
          "contact_uuid" => contact.uuid,
          "interaction_type" => "call",
          "subject" => "#{prefix} #{k}",
          "occurred_at" => DateTime.add(now, -k * 60, :second)
        })

      i
    end
  end

  test "the contact feed shows the newest 100 interactions and says so", %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Busy Contact"})
    rows = log_interactions(contact, 101, "Call")
    oldest = List.last(rows)

    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}?tab=interactions")

    assert has_element?(
             view,
             "#crm-interactions-truncated",
             "Showing the newest 100 interactions."
           )

    assert has_element?(view, "#crm-interaction-#{hd(rows).uuid}")
    refute has_element?(view, "#crm-interaction-#{oldest.uuid}")
  end

  test "Show older brings the older interactions in", %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Long History"})
    rows = log_interactions(contact, 101, "Call")
    oldest = List.last(rows)

    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}?tab=interactions")
    refute has_element?(view, "#crm-interaction-#{oldest.uuid}")

    view |> element("#crm-interactions-show-older") |> render_click()

    assert has_element?(view, "#crm-interaction-#{oldest.uuid}")
    refute has_element?(view, "#crm-interactions-truncated")

    # An interaction logged elsewhere refreshes the feed; what Show older
    # brought in stays.
    {:ok, newest} =
      Interactions.create_interaction(%{
        "contact_uuid" => contact.uuid,
        "interaction_type" => "call",
        "subject" => "Brand new",
        "occurred_at" => DateTime.utc_now() |> DateTime.truncate(:second)
      })

    _ = render(view)
    _ = render(view)
    assert has_element?(view, "#crm-interaction-#{newest.uuid}")
    assert has_element?(view, "#crm-interaction-#{oldest.uuid}")
  end

  test "an overdue plan older than the newest 100 records still waits on the page",
       %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Overdue Contact"})

    {:ok, plan} =
      Interactions.create_interaction(%{
        "contact_uuid" => contact.uuid,
        "interaction_type" => "meeting",
        "subject" => "Forgotten plan",
        "status" => "planned",
        "occurred_at" =>
          DateTime.utc_now() |> DateTime.add(-365, :day) |> DateTime.truncate(:second)
      })

    log_interactions(contact, 101, "Call")

    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}?tab=interactions")

    assert render(view) =~ "Forgotten plan"
    assert has_element?(view, "#crm-interactions-truncated")
    assert [%{uuid: uuid}] = Interactions.list_involving(contact.uuid, statuses: ["planned"])
    assert uuid == plan.uuid
  end

  test "a short feed has no truncation note", %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Quiet Contact"})
    log_interactions(contact, 2, "Call")

    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}?tab=interactions")

    refute has_element?(view, "#crm-interactions-truncated")
  end

  test "an edit still saves after newer rows push its interaction out of the feed",
       %{conn: conn} do
    # The save stamps the actor, which must be a real user.
    {:ok, user} =
      Auth.register_user(%{
        "email" => "editor-#{System.unique_integer([:positive])}@example.test",
        "password" => "Sup3rSecret!24"
      })

    conn = put_test_scope(conn, fake_scope(user_uuid: user.uuid))
    {:ok, contact} = Contacts.create_contact(%{"name" => "Editing Contact"})
    rows = log_interactions(contact, 100, "Old")
    oldest = List.last(rows)
    target = "#crm-interactions-#{contact.uuid}"

    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}?tab=interactions")

    view |> with_target(target) |> render_click("edit_interaction", %{"uuid" => oldest.uuid})

    # A newer interaction logged elsewhere reloads the feed; the edited row
    # is now the 101st and leaves it.
    {:ok, _} =
      Interactions.create_interaction(%{
        "contact_uuid" => contact.uuid,
        "interaction_type" => "call",
        "subject" => "Brand new",
        "occurred_at" => DateTime.utc_now() |> DateTime.truncate(:second)
      })

    _ = render(view)
    _ = render(view)
    refute has_element?(view, "#crm-interaction-#{oldest.uuid}")

    view
    |> element("form[phx-change=composer_change]")
    |> render_change(%{"interaction" => %{"subject" => "Edited old"}})

    view |> element("button[phx-click=save_interaction]") |> render_click()

    assert Interactions.get_interaction(oldest.uuid).subject == "Edited old"
  end

  test "the drawer opens on a row that left the feed before it opened, not on an empty form",
       %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Raced Contact"})
    {:ok, other} = Contacts.create_contact(%{"name" => "Other Contact"})
    [foreign] = log_interactions(other, 1, "Foreign")
    oldest = contact |> log_interactions(101, "Old") |> List.last()

    {:ok, _} = Interactions.update_interaction(oldest, %{}, [%{raw_name: "Witness Wanda"}])

    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}?tab=interactions")
    refute has_element?(view, "#crm-interaction-#{oldest.uuid}")

    send(view.pid, {:crm_client, :compose, editing_uuid: oldest.uuid})
    assert view |> element("form[phx-change=composer_change]") |> render() =~ "Old 101"
    assert render(view) =~ "Witness Wanda"

    # A row deleted since Edit was clicked says so.
    {:ok, _} = Interactions.delete_interaction(Interactions.get_interaction(oldest.uuid))
    send(view.pid, {:crm_client, :compose, editing_uuid: oldest.uuid})
    assert render(view) =~ "This interaction no longer exists: someone deleted it."
    # The open path's own wording, not the save-time one the substring
    # above would match too.
    refute render(view) =~ "Your text is still here"

    # Another record's row is still refused.
    send(view.pid, {:crm_client, :compose, editing_uuid: foreign.uuid})
    refute view |> element("form[phx-change=composer_change]") |> render() =~ "Foreign 1"
  end

  test "renders the contact's name", %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Grace Hopper"})

    {:ok, _view, html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}")

    assert html =~ "Grace Hopper"
  end

  test "redirects to the contacts list for an unknown uuid", %{conn: conn} do
    assert {:error, {:live_redirect, %{to: to}}} =
             live(conn, "/en/admin/crm/contacts/#{Ecto.UUID.generate()}")

    assert to =~ "/admin/crm/contacts"
  end

  test "the trail is CRM / Contacts / <contact> (the rich in-body header stays, on purpose)",
       %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Grace Hopper"})

    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}")

    assert has_element?(view, "#test-page-section[href='#{admin()}/crm']", "CRM")
    assert has_element?(view, "#test-page-crumbs a[href='#{admin()}/crm/contacts']", "Contacts")
    assert has_element?(view, "#test-page-title", "Grace Hopper")
  end

  # The name is the header's title, linked to the contact, and the trail stops at
  # the list (`EditHeader`).
  test "the edit page's header names the contact and links to it", %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Grace Hopper"})

    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}/edit")

    assert has_element?(view, "#test-page-section[href='#{admin()}/crm']", "CRM")
    assert has_element?(view, "#test-page-crumbs a[href='#{admin()}/crm/contacts']", "Contacts")

    record = "[href='#{admin()}/crm/contacts/#{contact.uuid}']"

    refute has_element?(view, "#test-page-crumbs a" <> record)
    assert has_element?(view, "#test-page-title", "Edit Grace Hopper")
    assert has_element?(view, "a#test-page-heading" <> record, "Grace Hopper")
  end

  test "the show strip is core nav_tabs (border) with prefixed patch hrefs", %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Grace Hopper"})

    {:ok, view, html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}")

    assert html =~ ~s(role="tablist")
    assert html =~ "tabs-border"
    assert has_element?(view, "a.tab-active", "Overview")

    assert has_element?(
             view,
             ~s{a[href="#{admin()}/crm/contacts/#{contact.uuid}?tab=interactions"]},
             "Interactions"
           )
  end

  test "has no Orders tab when the host app's order bridge is unavailable", %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Grace Hopper"})

    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}")

    refute has_element?(view, "a[href$='?tab=orders']")
  end

  test "clamps an explicit ?tab=orders back to Overview when the order bridge is unavailable",
       %{conn: conn} do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Grace Hopper"})

    {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}?tab=orders")

    assert has_element?(view, "a.tab-active", "Overview")
  end

  describe "configured orders bridge" do
    test "shows the Orders tab with the bridge's rows", %{conn: conn} do
      put_bridge(OrdersBridge)
      {:ok, contact} = Contacts.create_contact(%{"name" => "Grace Hopper"})

      {:ok, view, html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}?tab=orders")

      assert has_element?(view, "a[href$='?tab=orders']")
      assert html =~ "#4711"
      assert html =~ "2026-01-02"
      assert html =~ "/host/orders/1"
    end

    test "a bridge that raises leaves the tab empty and the page rendered", %{conn: conn} do
      put_bridge(RaisingBridge)
      {:ok, contact} = Contacts.create_contact(%{"name" => "Grace Hopper"})

      {:ok, view, html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}?tab=orders")

      assert has_element?(view, "a[href$='?tab=orders']")
      assert html =~ "No orders yet"
    end

    test "a bridge call that times out leaves the contact page available", %{conn: conn} do
      put_bridge(ExitingBridge)
      {:ok, contact} = Contacts.create_contact(%{"name" => "Grace Hopper"})

      {:ok, view, html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}?tab=orders")

      assert has_element?(view, "a[href$='?tab=orders']")
      assert html =~ "No orders yet"
    end

    test "malformed rows are skipped, the good ones still render", %{conn: conn} do
      put_bridge(MalformedBridge)
      {:ok, contact} = Contacts.create_contact(%{"name" => "Grace Hopper"})

      {:ok, _view, html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}?tab=orders")

      assert html =~ "/host/orders/ok"
      assert html =~ "2026-02-03"
      refute html =~ "/host/orders/3"
      refute html =~ "No orders yet"
    end

    test "a bridge that does not return a list leaves the tab empty", %{conn: conn} do
      put_bridge(NotAListBridge)
      {:ok, contact} = Contacts.create_contact(%{"name" => "Grace Hopper"})

      {:ok, _view, html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}?tab=orders")

      assert html =~ "No orders yet"
    end

    test "a configured module that is not loadable hides the tab", %{conn: conn} do
      put_bridge(Does.Not.Exist)
      {:ok, contact} = Contacts.create_contact(%{"name" => "Grace Hopper"})

      {:ok, view, _html} = live(conn, "/en/admin/crm/contacts/#{contact.uuid}")

      refute has_element?(view, "a[href$='?tab=orders']")
    end
  end
end
