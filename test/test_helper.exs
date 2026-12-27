Mimic.copy(Slack.API)
Mimic.copy(Slack.MessageServer)
Mimic.copy(Slack.TestBot)
Mimic.copy(WebSockex)
Mimic.copy(:public_key)

# Requests made with `Req` are answered by `Req.Test` stubs, so nothing is sent.
Req.default_options(plug: {Req.Test, Slack.API})

ExUnit.start()
