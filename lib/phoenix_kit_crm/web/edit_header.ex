defmodule PhoenixKitCRM.Web.EditHeader do
  @moduledoc """
  The admin header of an edit page, named by its record.

  The bar shows the record's name, linked to the record's own page, the tab
  reads "Edit <name>", and the trail stops at the list. The titles come from
  core's `PhoenixKitWeb.PageHeading.assign_edit/3` (so the wording and its
  translations match every other admin edit page); this helper adds the two
  things the CRM's forms need on top: the name may be a list of candidates (a
  contact's name, then its email), and the crumbs are assigned in the same
  call.

  Call it from `handle_params/3`: core's admin `on_mount` clears
  `page_heading` on every `handle_params` after the first.
  """

  import Phoenix.Component, only: [assign: 3]

  alias PhoenixKitWeb.PageHeading

  @type crumb :: %{label: String.t(), path: String.t()}

  @doc """
  Assigns `page_title`, `page_heading`, `page_heading_path` and `page_crumbs`
  for the edit page of the record called `name`. `crumbs` are the levels above
  the record; `path` is the record's own page, `nil` when it has none (the
  heading is then plain text).

  `name` may be a list of candidates: the first one that is not blank is used,
  and "Untitled" when none is.
  """
  @spec assign_edit(
          Phoenix.LiveView.Socket.t(),
          String.t() | nil | [String.t() | nil],
          [crumb()],
          String.t() | nil
        ) :: Phoenix.LiveView.Socket.t()
  def assign_edit(socket, name, crumbs, path \\ nil) do
    socket
    |> PageHeading.assign_edit(pick_name(name), path: path)
    |> assign(:page_crumbs, crumbs)
  end

  @doc """
  The first candidate that is not blank, trimmed; `nil` when there is none
  (core's `PageHeading` then shows "Untitled").
  """
  @spec pick_name(String.t() | nil | [String.t() | nil]) :: String.t() | nil
  def pick_name(candidates) when is_list(candidates), do: Enum.find_value(candidates, &present/1)
  def pick_name(name), do: present(name)

  defp present(name) when is_binary(name) do
    case String.trim(name) do
      "" -> nil
      trimmed -> trimmed
    end
  end

  defp present(_name), do: nil
end
