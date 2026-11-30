# BYOT

BYOT is a native iOS client for [OpenCode](https://opencode.ai), the open-source coding agent. It connects to the OpenCode server running on your own computer and lets you drive real coding sessions from your iPhone.

[**Download on the App Store**](https://apps.apple.com/us/app/byot/id6782403920) · [byot.app](https://byot.app)

> Looking for the official OpenCode iOS app from Anomaly? Get it [on the App Store](https://apps.apple.com/us/app/opencode/id6788226734). BYOT is an independent, community-built client.

<p align="center">
  <img src="docs/app-store/screenshots/en-US/iphone-6.9/01-sessions.png" alt="Sessions across projects on a Mac mini server, with live Working and Idle status" width="32%">
  <img src="docs/app-store/screenshots/en-US/iphone-6.9/02-live-turn.png" alt="A live turn: reasoning, search, read, write, and edit tool calls with task progress" width="32%">
  <img src="docs/app-store/screenshots/en-US/iphone-6.9/03-answer-questions.png" alt="OpenCode asks which rate limiter to use, with choices or a custom answer" width="32%">
</p>
<p align="center">
  <img src="docs/app-store/screenshots/en-US/iphone-6.9/04-approve-permissions.png" alt="A bash permission request: allow once, always allow, or reject" width="32%">
  <img src="docs/app-store/screenshots/en-US/iphone-6.9/05-turn-complete.png" alt="The finished turn: all upload tests pass, with a summary of the changed files" width="32%">
  <img src="docs/app-store/screenshots/en-US/iphone-6.9/06-review-changes.png" alt="Reviewing the session diff on the phone" width="32%">
</p>

## What it does

- Browse the projects and sessions on your server
- Send prompts and watch the full turn stream live — assistant text, reasoning, files, patches
- See every tool call with its input, progress, output, and errors
- Review session diffs before you trust the result
- Answer permission requests: allow once, always allow, or reject
- Answer questions with choices or your own text
- Get optional push alerts for approvals, questions, completed turns, and errors ([setup](push/README.md))
- Keep unsent drafts and attachments on this iPhone across session changes and app relaunches
- Queue follow-up prompts while a turn runs, or steer the current one
- Pick the model per prompt from your server's own catalog
- Follow your device's appearance, or choose Light or Dark from the home screen's information button

## Requirements

- An OpenCode server (1.18+) on a machine you control — `opencode serve`
- Reachable from your phone over **HTTPS** with Basic auth. [Tailscale](https://tailscale.com) (`tailscale serve`) is the usual path; any valid TLS endpoint works. Plain HTTP is used only for a local network IP address found nearby (`opencode serve --mdns`) or added with a pairing code.
- Add it by scanning the code from `opencode pair --remote` (OpenCode 2, works from anywhere), a pairing code from [`scripts/byot-pair-qr.sh`](scripts/byot-pair-qr.sh), finding it nearby, or typing the address ([details](docs/features/server-pairing.md)).

## Development

For the public landing page, see [web/README.md](./web/README.md).

Requires Xcode 16+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen
open BYOT.xcodeproj
```

Run the tests with the BYOT scheme, or:

```bash
xcodebuild test -project BYOT.xcodeproj -scheme BYOT -destination 'platform=iOS Simulator,name=iPhone 16'
```

The [OpenCode service layers](docs/opencode-service-layers.md) explain adapter
composition, dependency injection, discovery lifetime, and test seams.

## Privacy and usage data

There is no BYOT account. Prompts, code and files travel between your iPhone
and your own OpenCode server. byot can send seven kinds of anonymous usage
events (app opened, server connected, session started, turn requested, turn
completed, error category, star or review ask) to PostHog, but only after you turn that on in
the one-time question or in About byot → Privacy. It never sends prompts,
code, server addresses, or project names; the full contract is in
[docs/features/telemetry.md](docs/features/telemetry.md). Set
`BYOT_TELEMETRY_DISABLED=1` or pass `--telemetry-disabled` to force it off.

## Status

Early, and the surface is intentionally small. Expect rough edges — [issues](https://github.com/steventsao/byot/issues) welcome.

## License

[MIT](./LICENSE). Bundled [Open Runde](https://github.com/lauridskern/open-runde) fonts keep their own license — see [Sources/Resources/THIRD-PARTY-NOTICES.txt](./Sources/Resources/THIRD-PARTY-NOTICES.txt).
