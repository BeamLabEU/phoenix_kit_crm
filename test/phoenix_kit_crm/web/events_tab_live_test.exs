defmodule PhoenixKitCRM.Web.EventsTabLiveTest do
  @moduledoc """
  The Events tab's times and pager, which are core's `<.time_ago>` and
  `<.pagination_controls>`.
  """
  use PhoenixKitCRM.LiveCase

  alias PhoenixKitCRM.{Activity, Contacts}
  alias PhoenixKitCRM.Test.Repo

  defp log_event(contact, at) do
    {:ok, entry} =
      Activity.log("crm.contact_updated",
        resource_type: "crm_contact",
        resource_uuid: contact.uuid
      )

    entry |> Ecto.Changeset.change(inserted_at: at) |> Repo.update!()
  end

  setup do
    {:ok, contact} = Contacts.create_contact(%{"name" => "Anna Events"})
    {:ok, contact: contact, path: "/en/admin/crm/contacts/#{contact.uuid}?tab=events"}
  end

  # `<.time_ago>` titles itself in the site's zone, over the row's own title:
  # the pointer must go through it, or the hover shows the wrong zone.
  test "hovering an event's time shows it in the viewer's timezone",
       %{conn: conn, contact: contact, path: path} do
    entry = log_event(contact, ~U[2026-01-15 10:00:00.000000Z])
    conn = put_test_scope(conn, fake_scope(user_timezone: "Europe/Tallinn"))

    {:ok, view, _html} = live(conn, path)

    assert has_element?(
             view,
             "div[title='2026-01-15 12:00'] time#crm-event-time-#{entry.uuid}.pointer-events-none"
           )
  end

  test "an event's time keeps itself current in the browser",
       %{conn: conn, contact: contact, path: path} do
    entry = log_event(contact, ~U[2026-01-15 10:00:00.000000Z])
    {:ok, view, _html} = live(put_test_scope(conn, fake_scope()), path)

    assert has_element?(view, "time#crm-event-time-#{entry.uuid}[phx-hook='TimeAgo']")
  end

  # Core's long time-ago style comes with the core release after 3.15.0.
  @tag :needs_unreleased_core
  test "an event's time reads in words: \"5 minutes ago\"",
       %{conn: conn, contact: contact, path: path} do
    at = DateTime.utc_now() |> DateTime.add(-(5 * 60 + 5), :second)
    entry = log_event(contact, at)
    {:ok, view, _html} = live(put_test_scope(conn, fake_scope()), path)

    assert has_element?(
             view,
             "time#crm-event-time-#{entry.uuid}[data-style='long']",
             "5 minutes ago"
           )
  end

  test "the pager offers the first and the last page, and turns the page in place",
       %{conn: conn, contact: contact, path: path} do
    for n <- 1..121,
        do: log_event(contact, DateTime.add(~U[2026-01-15 10:00:00.000000Z], n, :minute))

    {:ok, view, _html} = live(put_test_scope(conn, fake_scope()), path)
    page = fn n -> element(view, "button[phx-click='events_page']", ~r/\A\s*#{n}\s*\z/) end

    assert has_element?(page.(7))
    render_click(page.(7))
    assert has_element?(view, "button[phx-click='events_page'][aria-current='page']", "7")
    assert has_element?(view, "time[datetime^='2026-01-15T10:01:00']")
    assert has_element?(page.(1))
  end
end
