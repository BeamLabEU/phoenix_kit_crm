defmodule PhoenixKitCRM.UkLocaleTest do
  @moduledoc """
  Pins the Ukrainian (`uk`) catalogue: the same msgids as `default.pot`, no
  empty or fuzzy entries, the `%{...}` bindings kept, three plural forms, and
  live lookups through the module's backend.
  """

  use ExUnit.Case, async: true

  alias PhoenixKitCRM.Gettext, as: CRMGettext

  @gettext_dir Path.expand("../../priv/gettext", __DIR__)
  @pot_path Path.join(@gettext_dir, "default.pot")
  @uk_path Path.join([@gettext_dir, "uk", "LC_MESSAGES", "default.po"])

  defp messages(path), do: Expo.PO.parse_file!(path).messages

  defp text(nil), do: nil
  defp text(iodata), do: IO.iodata_to_binary(iodata)

  # A msgid alone is not unique: `pgettext` entries repeat it under a context.
  defp by_key(messages) do
    Map.new(messages, &{{text(&1.msgctxt), text(&1.msgid)}, &1})
  end

  defp translations(%Expo.Message.Singular{msgstr: msgstr}), do: [text(msgstr)]

  defp translations(%Expo.Message.Plural{msgstr: forms}),
    do: forms |> Enum.sort() |> Enum.map(fn {_index, msgstr} -> text(msgstr) end)

  defp source(%Expo.Message.Singular{msgid: msgid}), do: text(msgid)
  defp source(%Expo.Message.Plural{msgid_plural: msgid_plural}), do: text(msgid_plural)

  defp bindings(string),
    do: ~r/%\{\w+\}/ |> Regex.scan(string) |> List.flatten() |> Enum.uniq() |> Enum.sort()

  describe "uk catalogue" do
    test "has exactly the msgids of default.pot" do
      pot = @pot_path |> messages() |> by_key() |> Map.keys() |> MapSet.new()
      uk = @uk_path |> messages() |> by_key() |> Map.keys() |> MapSet.new()

      assert MapSet.size(pot) > 0
      assert MapSet.difference(pot, uk) == MapSet.new(), "missing from uk"
      assert MapSet.difference(uk, pot) == MapSet.new(), "not in default.pot"
      assert length(messages(@uk_path)) == MapSet.size(uk), "duplicate entries"
    end

    test "has no empty msgstr and no fuzzy entries" do
      uk = messages(@uk_path)

      empty = for message <- uk, "" in translations(message), do: text(message.msgid)

      fuzzy =
        for message <- uk,
            Expo.Message.has_flag?(message, "fuzzy"),
            do: text(message.msgid)

      assert empty == []
      assert fuzzy == []
    end

    test "gives every plural entry three forms" do
      plurals = for %Expo.Message.Plural{} = message <- messages(@uk_path), do: message

      assert plurals != []
      assert Enum.reject(plurals, &(Map.keys(&1.msgstr) |> Enum.sort() == [0, 1, 2])) == []
    end

    test "keeps the %{...} bindings of every msgid in every form" do
      uk = messages(@uk_path)

      # Guard against a vacuous pass: some msgids really carry bindings.
      assert Enum.any?(uk, &(bindings(source(&1)) != []))

      mismatched =
        for message <- uk,
            translation <- translations(message),
            bindings(translation) != bindings(source(message)),
            do: {source(message), translation}

      assert mismatched == []
    end
  end

  describe "live lookups" do
    test "uk is a known locale of the backend" do
      assert "uk" in Gettext.known_locales(CRMGettext)
    end

    test "resolves tab, role and status strings" do
      Gettext.with_locale(CRMGettext, "uk", fn ->
        for {msgid, expected} <- [
              {"Overview", "Огляд"},
              {"Companies", "Компанії"},
              {"Supplier", "Постачальник"},
              {"Party roles", "Ролі контрагентів"},
              {"Active", "Активний"}
            ] do
          assert Gettext.dgettext(CRMGettext, "default", msgid) == expected
        end

        assert Gettext.dpgettext(CRMGettext, "default", "status filter tab", "Active") ==
                 "Активні"
      end)
    end

    test "picks the plural form by the count" do
      Gettext.with_locale(CRMGettext, "uk", fn ->
        for {count, expected} <- [
              {1, "1 контакт"},
              {2, "2 контакти"},
              {5, "5 контактів"},
              {11, "11 контактів"},
              {21, "21 контакт"},
              {22, "22 контакти"},
              {112, "112 контактів"}
            ] do
          assert Gettext.dngettext(
                   CRMGettext,
                   "default",
                   "%{count} contact",
                   "%{count} contacts",
                   count
                 ) == expected
        end
      end)
    end
  end
end
