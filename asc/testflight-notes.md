BYOT 1.0.45 — quote a reply, see which model Automatic used, one working sign per turn

New in this build:
• Quote in reply: touch and hold an assistant reply and choose "Quote in reply". The reply goes into the composer as "> " lines, below anything you had already typed. In "Select text", select part of a reply and choose "Quote in reply" from the edit menu to quote just that part.
• With Automatic selected, the composer names the model the last reply ran on, and the model picker says "Server default · last reply used <model>". A new session with no replies still says Automatic.
• While a turn runs there is one working sign: the "Working for …" line at the end of the conversation (plus the running tool's own row when its run is open). The header no longer shows "Working" or the context ring; context and usage stay in the session menu's "Context and usage" sheet. Idle, Connecting and Reconnecting still show in the header.

Fixes in this build:
• OpenCode v2 servers (2.3 / 2.4) now report as compatible instead of degraded.
• Plain prompts automatically retry once when a stale mobile keep-alive or TLS session drops (-1005 / -1200) before the server responds.
• Tapping "Later" on the GitHub star prompt now raises the turn bar above your current turn count instead of re-asking every 6 days.
• Usage data now reports to BYOT's own PostHog project with clearer turn-failure classes.
• Includes the 1.0.44 long-turn responsiveness fix.

Please test:
• Quote a whole reply with a draft already typed: the draft stays and the quote follows it. Quote twice: both quotes are kept.
• In "Select text", quote a phrase: only that phrase is quoted and the sheet closes.
• During a long running turn, scroll up inside it and rest there: the app stays smooth.
• Check in English and in Simplified Chinese.
