defmodule PhoenixKitCRM.I18nTest do
  @moduledoc """
  Smoke test for the per-module i18n wiring.

  Confirms that:
    * Every admin tab registered by `PhoenixKitCRM.admin_tabs/0`
      carries `gettext_backend: PhoenixKitCRM.Gettext`.
    * Locale switching on the module's own backend produces translated
      labels for at least one well-known msgid (regression guard for
      the `priv/gettext/<locale>/LC_MESSAGES/default.po` shipping with
      the package).
    * Falls back to the raw msgid for an unknown locale.
  """

  use ExUnit.Case, async: true

  alias PhoenixKit.Dashboard.Tab
  alias PhoenixKitCRM.Gettext, as: CRMGettext

  describe "admin_tabs/0 wiring" do
    test "every tab carries the module's own gettext backend" do
      for tab <- PhoenixKitCRM.admin_tabs() do
        assert tab.gettext_backend == CRMGettext,
               "Tab #{inspect(tab.id)} is missing or wrong gettext_backend " <>
                 "(got #{inspect(tab.gettext_backend)})"
      end
    end
  end

  # These msgids are looked up at runtime (tab and column labels), so they must
  # outlive their macro call sites. `mix gettext.extract` puts the flag back on
  # every run, and a flagged entry goes with its last call site.
  describe "hand-maintained msgids" do
    test "carry no elixir-autogen flag" do
      root = Path.expand("../../priv/gettext", __DIR__)
      files = [Path.join(root, "default.pot") | Path.wildcard("#{root}/*/LC_MESSAGES/default.po")]
      assert length(files) == 5

      for file <- files, msgid <- ~w(CRM Organizations Organization) do
        message =
          Enum.find(Expo.PO.parse_file!(file).messages, &(IO.iodata_to_binary(&1.msgid) == msgid))

        assert message, "#{file} has no #{inspect(msgid)}"

        refute Expo.Message.has_flag?(message, "elixir-autogen"),
               "#{Path.relative_to_cwd(file)}: strip the elixir-autogen flag from #{inspect(msgid)}"
      end
    end
  end

  describe "Tab.localized_label/1 against the module's catalogue" do
    test "ru locale resolves the parent 'CRM' tab to 'CRM'" do
      parent = Enum.find(PhoenixKitCRM.admin_tabs(), &(&1.id == :admin_crm))

      Gettext.with_locale(CRMGettext, "ru", fn ->
        assert Tab.localized_label(parent) == "CRM"
      end)
    end

    test "ru locale resolves the 'Overview' tab to 'Обзор'" do
      tab = Enum.find(PhoenixKitCRM.admin_tabs(), &(&1.id == :admin_crm_overview))

      Gettext.with_locale(CRMGettext, "ru", fn ->
        assert Tab.localized_label(tab) == "Обзор"
      end)
    end

    test "et locale resolves the 'Overview' tab to 'Ülevaade'" do
      tab = Enum.find(PhoenixKitCRM.admin_tabs(), &(&1.id == :admin_crm_overview))

      Gettext.with_locale(CRMGettext, "et", fn ->
        assert Tab.localized_label(tab) == "Ülevaade"
      end)
    end

    test "unknown locale falls back to the raw msgid" do
      parent = Enum.find(PhoenixKitCRM.admin_tabs(), &(&1.id == :admin_crm))

      Gettext.with_locale(CRMGettext, "zz", fn ->
        assert Tab.localized_label(parent) == parent.label
      end)
    end
  end

  # Core's Settings overview (`/admin/settings`, core 3.11) lists and searches
  # the CRM section by the settings tab's `metadata`, translated through the
  # tab's backend. Driven through core's own reader, so a renamed key or a
  # missing translation shows here.
  describe "the settings tab on core's Settings overview" do
    alias PhoenixKitWeb.Live.Settings.Sections

    defp crm_section do
      [section] =
        Sections.from_tabs(PhoenixKitCRM.settings_tabs(),
          module_tab_ids: [:admin_settings_crm],
          module_descriptions: %{}
        )

      section
    end

    test "every group opens a tab the settings page knows" do
      section = crm_section()

      assert Enum.map(section.groups, & &1.path) ==
               Enum.map(~w(general roles party-roles), &(section.path <> "?tab=" <> &1))
    end

    for locale <- ~w(et ru uk) do
      test "the description, groups and items are translated in #{locale}" do
        Gettext.with_locale(CRMGettext, unquote(locale), fn ->
          section = crm_section()
          assert section.description != PhoenixKitCRM.settings_tabs() |> hd() |> description()

          for group <- section.groups do
            assert group.label != group.msgid, "#{group.msgid} is untranslated"

            for item <- group.items,
                do: assert(item.label != item.msgid, "#{item.msgid} is untranslated")
          end
        end)
      end
    end

    test "a search in the page's language and by an untranslated keyword finds the tab" do
      Gettext.with_locale(CRMGettext, "ru", fn ->
        section = crm_section()

        assert [%{path: path} | _] = Sections.search([section], "роли сторон")
        assert path =~ "?tab=party-roles"

        assert Enum.any?(Sections.search([section], "supplier"), &(&1.path =~ "party-roles"))
      end)
    end

    defp description(tab), do: tab.metadata.description
  end
end
