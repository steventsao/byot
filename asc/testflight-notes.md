BYOT 1.0.46 — catches up with OpenCode 2.6

Everything in 1.0.45 is here too.

New in this build:
• Changes on OpenCode 2: with a current OpenCode 2 server, Changes has a "Turn" tab that shows the files one turn changed. Before, OpenCode 2 only showed uncommitted and branch changes.

Fixes in this build:
• Subagents on OpenCode 2.6: the card names the agent, shows what it is doing and opens its conversation again. OpenCode renamed the tool and moved its record, so the card had been missing.
• A compaction that fails on OpenCode 2.6 no longer shows as a finished one or resets the context count. If you asked for it, byot says why it failed.
• A prompt queued on OpenCode 2.6 takes its place in the conversation when the server delivers it.
• When another client (the terminal app, the desktop app) switches the agent or model of an OpenCode 2 session, the conversation and the composer follow at once.
• A session archived on another client leaves the session list right away; one that is restored comes back.
• A prompt or reply part that is only spaces or line breaks no longer draws an empty bubble.

Please test, on an OpenCode 2 server (2.6 if you can):
• Ask for something that starts a subagent, then tap its card.
• Run a turn that edits a file, then open Changes: the "Turn" tab lists that turn's files.
• With the session open on your phone, switch agent or model from the OpenCode terminal app: the phone shows the switch without a reload.
• Archive a session from another client while the session list is open.
• OpenCode 1 servers should behave as before.
• Check in English and in Simplified Chinese.

Not tested yet
• Checked in the simulator against real OpenCode 2.6.5 and 1.19.6 servers with a stand-in model. Subagents were checked with recorded data only, and nothing was run on a physical device.
