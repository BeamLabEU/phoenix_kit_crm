defmodule PhoenixKitCRM.Schemas.VarcharLengthTest do
  @moduledoc """
  A `varchar(n)` column counts code points; `validate_length/3` counts
  graphemes unless told otherwise. A decomposed accent ("e" + U+0301) is one
  grapheme and two code points, so a value could pass the changeset and
  then raise `string_data_right_truncation` on the write — a crashed form
  instead of a field error. Every length check on a varchar column counts
  code points.
  """
  use ExUnit.Case, async: true

  alias PhoenixKitCRM.Schemas.{
    Company,
    CompanyMembership,
    Contact,
    ContactList,
    Interaction,
    InteractionParty
  }

  # `n` graphemes, `2n` code points.
  defp decomposed(n), do: String.duplicate("é", n)

  defp error_on?(changeset, field), do: Keyword.has_key?(changeset.errors, field)

  test "the fixture is shorter in graphemes than in code points" do
    assert String.length(decomposed(26)) == 26
    assert length(String.codepoints(decomposed(26))) == 52
  end

  for {field, limit} <- [name: 255, website: 255, phone: 50, industry: 255, logo_url: 500] do
    test "company #{field} is refused past #{limit} code points" do
      over = decomposed(div(unquote(limit), 2) + 1)
      attrs = Map.put(%{"name" => "X"}, to_string(unquote(field)), over)
      assert error_on?(Company.changeset(%Company{}, attrs), unquote(field))
    end
  end

  for {field, limit} <- [name: 255, phone: 50] do
    test "contact #{field} is refused past #{limit} code points" do
      over = decomposed(div(unquote(limit), 2) + 1)
      attrs = Map.put(%{"name" => "X"}, to_string(unquote(field)), over)
      assert error_on?(Contact.changeset(%Contact{}, attrs), unquote(field))
    end
  end

  test "a membership's role and department are refused past 255 code points" do
    cs =
      CompanyMembership.changeset(%CompanyMembership{}, %{
        role_in_company: decomposed(128),
        department: decomposed(128)
      })

    assert error_on?(cs, :role_in_company)
    assert error_on?(cs, :department)
  end

  test "a list's name is refused past 255 code points" do
    cs = ContactList.changeset(%ContactList{}, %{"name" => decomposed(128)})
    assert error_on?(cs, :name)
  end

  test "an interaction's subject is refused past 255 code points, on create and on edit" do
    attrs = %{"subject" => decomposed(128)}
    assert error_on?(Interaction.changeset(%Interaction{}, attrs), :subject)
    assert error_on?(Interaction.update_changeset(%Interaction{}, attrs), :subject)
  end

  test "a party's free-text name is refused past 255 code points" do
    cs = InteractionParty.changeset(%InteractionParty{}, %{"raw_name" => decomposed(128)})
    assert error_on?(cs, :raw_name)
  end

  test "a value that fits in code points is still accepted" do
    cs = Company.changeset(%Company{}, %{"name" => "X", "phone" => decomposed(25)})
    refute error_on?(cs, :phone)
  end
end
