defmodule PhoenixKitCRM.Web.EditHeader do
  @moduledoc """
  The admin header of an edit page, named by its record.

  On a core that has `page_heading` (`PhoenixKitWeb.PageHeading`, released
  after 3.11.0) the bar shows the record's name, linked to the record's own
  page, and the tab reads "Edit <name>"; the trail stops at the list.

  On a core without it the layout ignores `page_heading`, and dropping the
  record crumb would leave the page with no link to the record at all
  (Cancel goes to the list). There the header stays what it was: the record
  is the last crumb, linked, and the title is "Edit". A record with no page
  of its own (a party role) has no crumb to keep, so its title carries the
  name on either core.

  Core's own `PhoenixKitWeb.PageHeading.assign_edit/3` is not called: it does
  not exist on this module's floor, and the strings here are translated in
  this module's catalogue. When the floor passes the core release that
  carries `page_heading`, the fallback (and `supported?/0`) can go.

  Call it from `handle_params/3`: core's admin `on_mount` clears
  `page_heading` on every `handle_params` after the first.
  """

  use Gettext, backend: PhoenixKitCRM.Gettext

  import Phoenix.Component, only: [assign: 2]

  @type crumb :: %{label: String.t(), path: String.t()}

  @doc """
  Assigns `page_title`, `page_heading`, `page_heading_path` and `page_crumbs`
  for the edit page of the record called `name`. `crumbs` are the levels above
  the record; `path` is the record's own page, `nil` when it has none.

  `name` may be a list of candidates (a contact's name, then its email): the
  first one that is not blank is used.
  """
  @spec assign_edit(
          Phoenix.LiveView.Socket.t(),
          String.t() | nil | [String.t() | nil],
          [crumb()],
          String.t() | nil
        ) :: Phoenix.LiveView.Socket.t()
  def assign_edit(socket, name, crumbs, path \\ nil) do
    assign(socket, assigns(name, crumbs, path, supported?()))
  end

  @doc "Whether this core's header renders `page_heading`."
  @spec supported?() :: boolean()
  def supported?, do: Code.ensure_loaded?(PhoenixKitWeb.PageHeading)

  @doc """
  The four assigns as a keyword list, for a core that has `page_heading`
  (`heading?` true) or one that does not. Pure, so both are testable on
  whichever core the suite runs against.
  """
  @spec assigns(String.t() | nil | [String.t() | nil], [crumb()], String.t() | nil, boolean()) ::
          keyword()
  def assigns(name, crumbs, path, heading?)

  def assigns(name, crumbs, path, true) do
    name = display_name(name)

    [
      page_title: gettext("Edit %{name}", name: name),
      page_heading: name,
      page_heading_path: path,
      page_crumbs: crumbs
    ]
  end

  def assigns(name, crumbs, nil, false) do
    [
      page_title: gettext("Edit %{name}", name: display_name(name)),
      page_heading: nil,
      page_heading_path: nil,
      page_crumbs: crumbs
    ]
  end

  def assigns(name, crumbs, path, false) when is_binary(path) do
    [
      page_title: gettext("Edit"),
      page_heading: nil,
      page_heading_path: nil,
      page_crumbs: crumbs ++ [%{label: display_name(name), path: path}]
    ]
  end

  @doc """
  The name as shown: the first candidate that is not blank, trimmed, or
  "Untitled" when there is none.
  """
  @spec display_name(String.t() | nil | [String.t() | nil]) :: String.t()
  def display_name(candidates) when is_list(candidates) do
    Enum.find_value(candidates, gettext("Untitled"), &present/1)
  end

  def display_name(name), do: display_name([name])

  defp present(name) when is_binary(name) do
    case String.trim(name) do
      "" -> nil
      trimmed -> trimmed
    end
  end

  defp present(_name), do: nil
end
