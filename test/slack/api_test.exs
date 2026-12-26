defmodule Slack.APITest do
  use ExUnit.Case, async: true
  use Mimic

  # Runs the real `Req.post/2` and its request steps, including the one that
  # encodes the form, and answers from a last step that hands the encoded body
  # to the test, so nothing is sent.
  defp capture_form(test_pid) do
    expect(Req, :post, fn req, opts ->
      capture = fn request ->
        send(test_pid, {:form, URI.decode_query(IO.iodata_to_binary(request.body))})
        {request, Req.Response.new(status: 200, body: %{"ok" => true})}
      end

      req = Req.Request.append_request_steps(req, capture: capture)
      Mimic.call_original(Req, :post, [req, opts])
    end)
  end

  describe "post/3" do
    test "sends a list value as a JSON string" do
      capture_form(self())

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
      capture_form(self())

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
      capture_form(self())

      blocks = Jason.encode!([%{"type" => "divider"}])

      assert {:ok, _} =
               Slack.API.post("chat.postMessage", "xoxb-test", %{channel: "C1", blocks: blocks})

      assert_receive {:form, form}
      assert form["blocks"] == blocks
    end
  end
end
