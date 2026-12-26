defmodule PhoenixKitCRM.SiblingTable do
  @moduledoc """
  Schemaless reads of another module's table (the staff people, the
  projects' extension rows), on the install's schema prefix.

  `use PhoenixKit.SchemaPrefix` only prefixes Ecto schemas; a query on a
  string source is unprefixed, so on a `--prefix` install it reads
  `public` (or whatever `search_path` says) and finds nothing. These
  helpers put the configured `config :phoenix_kit, prefix:` on such a
  query, and qualify a table name for `to_regclass/1`. With no prefix
  configured both are no-ops.
  """

  import Ecto.Query, only: [put_query_prefix: 2]

  @doc "The configured schema prefix, or `nil` for the default install."
  @spec prefix() :: String.t() | nil
  def prefix do
    case Application.get_env(:phoenix_kit, :prefix) do
      prefix when is_binary(prefix) and prefix != "" -> prefix
      _ -> nil
    end
  end

  @doc """
  Puts the configured prefix on `query`. A CRM schema in the same query is
  unaffected: its `@schema_prefix` is that same configured prefix.
  """
  @spec prefixed(Ecto.Queryable.t(), String.t() | nil) :: Ecto.Query.t()
  def prefixed(query, prefix \\ prefix())

  def prefixed(query, nil), do: Ecto.Queryable.to_query(query)
  def prefixed(query, prefix), do: put_query_prefix(query, prefix)

  @doc "`table` qualified with the prefix, for `to_regclass($1)`."
  @spec qualified(String.t(), String.t() | nil) :: String.t()
  def qualified(table, prefix \\ prefix())

  def qualified(table, nil), do: table
  def qualified(table, prefix), do: ~s("#{String.replace(prefix, ~s("), ~s(""))}".#{table})
end
