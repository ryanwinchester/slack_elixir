defmodule Slack.APITest do
  use ExUnit.Case, async: true

  # Runs the real `Req.post/2` request steps, including the one that encodes
  # the form, and answers from a `Req.Test` stub that hands the encoded body to
  # the test, so nothing is sent.
  defp stub_post(test_pid) do
    Req.Test.stub(Slack.API, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      send(test_pid, {:form, URI.decode_query(body)})
      Req.Test.json(conn, %{"ok" => true})
    end)
  end

  describe "post/3" do
    test "sends a list of maps as a JSON string" do
      stub_post(self())

      blocks = [%{"type" => "section", "text" => %{"type" => "mrkdwn", "text" => "hi"}}]

      assert {:ok, _} =
               Slack.API.post("chat.postMessage", "xoxb-test", %{
                 channel: "C1",
                 text: "hi",
                 blocks: blocks
               })

      assert_receive {:form, form}
      assert form["channel"] == "C1"
      assert form["text"] == "hi"
      assert Jason.decode!(form["blocks"]) == blocks
    end

    test "sends a map value as a JSON string, given keyword args" do
      stub_post(self())

      metadata = %{"event_type" => "task_created", "event_payload" => %{"id" => 1}}

      assert {:ok, _} =
               Slack.API.post("chat.postMessage", "xoxb-test",
                 channel: "C1",
                 metadata: metadata
               )

      assert_receive {:form, form}
      assert form["channel"] == "C1"
      assert Jason.decode!(form["metadata"]) == metadata
    end

    test "leaves a value that is already a string as it is" do
      stub_post(self())

      blocks = Jason.encode!([%{"type" => "divider"}])

      assert {:ok, _} =
               Slack.API.post("chat.postMessage", "xoxb-test", %{channel: "C1", blocks: blocks})

      assert_receive {:form, form}
      assert form["blocks"] == blocks
    end

    test "leaves a comma-separated string, as `conversations.invite` takes, as it is" do
      stub_post(self())

      assert {:ok, _} =
               Slack.API.post("conversations.invite", "xoxb-test", %{
                 channel: "C1",
                 users: "U1,U2"
               })

      assert_receive {:form, form}
      assert form["users"] == "U1,U2"
    end

    test "leaves a struct that implements `String.Chars` as it was" do
      stub_post(self())

      assert {:ok, _} =
               Slack.API.post("chat.postMessage", "xoxb-test", %{
                 channel: "C1",
                 date: ~D[2026-12-27]
               })

      assert_receive {:form, form}
      assert form["date"] == "2026-12-27"
    end
  end
end
