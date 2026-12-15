BYOT 1.0.45 — OpenCode v2 compatibility, cleaner prompt retries, and telemetry fixes

Fixes in this build:
• OpenCode v2 servers (2.3 / 2.4) now report as compatible instead of degraded.
• Plain prompts automatically retry once when a stale mobile keep-alive or TLS session drops (-1005 / -1200) before the server responds.
• Tapping "Later" on the GitHub star prompt now raises the turn bar above your current turn count instead of re-asking every 6 days.
• Usage data now reports to BYOT's own PostHog project with clearer turn-failure classes.
• Includes the 1.0.44 long-turn responsiveness fix.
