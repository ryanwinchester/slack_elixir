defmodule Slack.MessageQueueTest do
  use ExUnit.Case, async: false
  use Mimic

  import ExUnit.CaptureLog

  # The server runs in its own process, and sends its first message after one
  # second, and then one a second.
  @wait_ms 4_000

  setup :set_mimic_global

  setup do
    start_supervised!({Registry, keys: :unique, name: Slack.MessageServerRegistry})

    bot = %Slack.Bot{
      id: "bot-123",
      module: Slack.TestBot,
      token: "xoxb-test",
      team_id: "team-123",
      user_id: "user-123"
    }

    server = start_supervised!({Slack.MessageServer, {bot, "C1"}})

    test_pid = self()

    stub(Slack.API, :post, fn "chat.postMessage", "xoxb-test", args ->
      if args[:text] == "boom", do: raise(ArgumentError, "boom")

      send(test_pid, {:posted, args})
      {:ok, %{}}
    end)

    %{server: server}
  end

  test "drops a message that is not a string, map or keyword list, and sends the next",
       %{server: server} do
    log =
      capture_log(fn ->
        GenServer.cast(server, {:add, 123})
        GenServer.cast(server, {:add, "after the invalid message"})

        assert_receive {:posted, %{channel: "C1", text: "after the invalid message"}}, @wait_ms
      end)

    assert Process.alive?(server)
    assert log =~ "dropping message 123"
  end

  test "drops a message that fails to send, and sends the next", %{server: server} do
    log =
      capture_log(fn ->
        GenServer.cast(server, {:add, "boom"})
        GenServer.cast(server, {:add, %{text: "after the failure", blocks: [%{type: "divider"}]}})

        assert_receive {:posted, %{channel: "C1", text: "after the failure"}}, @wait_ms
      end)

    assert Process.alive?(server)
    assert log =~ "dropping message \"boom\""
    assert log =~ "boom"
    # The stacktrace is kept, so a bug in the code that sends is easy to find.
    assert log =~ "message_queue_test.exs"
  end
end
