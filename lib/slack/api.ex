defmodule Slack.API do
  @moduledoc """
  Slack Web API.
  """

  require Logger

  @base_url "https://slack.com/api"

  @doc """
  Req client for Slack API.
  """
  @spec client(String.t()) :: Req.Request.t()
  def client(token) do
    Req.new(base_url: @base_url, auth: {:bearer, token})
  end

  @doc """
  GET from Slack API.
  """
  @spec get(String.t(), String.t(), map() | keyword()) :: {:ok, map()} | {:error, term()}
  def get(endpoint, token, args \\ %{}) do
    result =
      Req.get(client(token),
        url: endpoint,
        params: args
      )

    case result do
      {:ok, %{body: %{"ok" => true} = body}} ->
        {:ok, body}

      {_, error} ->
        Logger.error(inspect(error))
        {:error, error}
    end
  end

  @doc """
  POST to Slack API.

  The `args` are sent as a form. A map value, or a list of maps, such as the
  `blocks` or `attachments` of `chat.postMessage`, is sent as a JSON string,
  which is how Slack takes structured values in a form. Any other value, such as
  the comma-separated string of `conversations.invite`, is sent as it is.
  """
  @spec post(String.t(), String.t(), map() | keyword()) :: {:ok, map()} | {:error, term()}
  def post(endpoint, token, args \\ %{}) do
    result =
      Req.post(client(token),
        url: endpoint,
        form: encode_form(args)
      )

    case result do
      {:ok, %{body: %{"ok" => true} = body}} ->
        {:ok, body}

      {_, error} ->
        Logger.error(inspect(error))
        {:error, error}
    end
  end

  @doc """
  GET pages from Slack API as a `Stream`.

  You can start at a cursor if you pass in `:next_cursor` as one of the `args`.
  Note that it is assumed to be an atom key. If you use a string key you'll
  end up with `next_cursor` parameter twice.
  """
  @spec stream(String.t(), String.t(), String.t(), map() | keyword()) :: Enumerable.t()
  def stream(endpoint, token, resource, args \\ %{}) do
    {starting_cursor, args} =
      args
      |> Map.new()
      |> Map.pop(:next_cursor, nil)

    Stream.resource(
      # start_fun
      fn -> starting_cursor end,

      # next_fun
      fn
        "" ->
          {:halt, nil}

        cursor ->
          case get(endpoint, token, Map.merge(args, %{next_cursor: cursor})) do
            {:ok, %{"ok" => true, ^resource => data} = body} ->
              cursor = get_in(body, ["response_metadata", "next_cursor"]) || ""
              {data, cursor}

            {_, error} ->
              raise "Error fetching #{resource}: #{inspect(error)}"
          end
      end,

      # end_fun
      fn acc ->
        acc
      end
    )
  end

  # `is_non_struct_map/1` needs Elixir 1.17, and the project supports `~> 1.15`.
  defguardp is_plain_map(term) when is_map(term) and not is_struct(term)

  # A form can't carry a map or a list of maps, so those are sent as JSON
  # strings. Structs are left alone, so that one that implements `String.Chars`
  # (such as `Date`) is still sent as it was before.
  defp encode_form(args) do
    Enum.map(args, fn {key, value} -> {key, encode_value(value)} end)
  end

  defp encode_value(value) when is_plain_map(value), do: Jason.encode!(value)

  defp encode_value(value) when is_list(value) do
    if Enum.all?(value, fn item -> is_plain_map(item) end) do
      Jason.encode!(value)
    else
      value
    end
  end

  defp encode_value(value), do: value
end
