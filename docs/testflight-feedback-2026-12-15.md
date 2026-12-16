# TestFlight feedback audit — December 15, 2026

Every submission App Store Connect returns for byot (app 6782403920): 76 screenshot reports and 2 crash reports, newest first, fetched 2026-12-15. All are from the owner. As in the [September audit](testflight-feedback-audit.md), reports are paraphrased; raw comments, screenshots, emails and signed URLs stay outside the repository. Dates are the UTC submission date. Every screenshot was looked at for this audit.

The newest report is from 2026-11-25, against 1.0.44. Nothing has been filed against 1.0.45 (`20261211124835`, `20261215003050`).

## Base

This branch, `tf-feedback/20261215`, starts from `f1a5207` (`fix/one-working-indicator`, PR #134), not from `main`:

- The latest TestFlight build, 1.0.45 (`20261215003050`), was not built from any pushed ref. No branch or tag carries `MARKETING_VERSION: 1.0.45`, no 1.0.45 release record exists, and there is no local archive.
- `main` (`4e2e3e8`) is still 1.0.43. 1.0.44, which is on the App Store, was built from `a4606f8` on `fix/live-turn-scroll-spin` (PR #129), which has not merged.
- `f1a5207` is the newest pushed ref that contains all of 1.0.44 (`ac369ed`) and the fix for the second-newest report.
- `tf-feedback/20261125-byot` (PR #136, `6676651`) has **not** merged into `main` or this base. Neither have PRs #129, #133, #134 or #135.

## Summary

| Status | Count |
| --- | --- |
| DONE (code and tests on this base) | 53 |
| IMPLEMENTED here | 2 |
| OBSOLETE (removed feature or crash in removed code) | 21 reports + 2 crashes |
| OPEN | 0 |
| NEEDS-DECISION | see below |

## Changes in this branch

| Report | Change | Files |
| --- | --- | --- |
| `AAYJ3gkOlrnf_zpEvM9ChNE` | PR #135 (`224468e`) applied unchanged with `git cherry-pick -n`; it is left **staged** so it reads apart from this run's own edits. Automatic names the model the server will run. | `OpenCodeAutomaticModel.swift` (new), `OpenCodeComposerCatalog.swift`, `OpenCodeModelPickerView.swift`, `OpenCodeProviderCatalog.swift`, `OpenCodeProviderModels.swift`, `OpenCodeSessionComposerView.swift`, `OpenCodeSessionStore.swift`, `OpenCodeV2Adapter.swift`, `Localizable.xcstrings`, `Tests/OpenCodeAutomaticModelTests.swift` |
| `AKKKHLpgDKdbfusZeotHt7Y` | Text and reasoning parts that are only whitespace are not drawn, so a prompt made of one no longer draws an empty pill and a reply no longer draws a blank slot. Unstaged. | `Sources/OpenCodeTranscriptParts.swift`, `Tests/OpenCodeTranscriptPartTests.swift` (`whitespaceTextDrawsNothing`) |

## Validation

iPhone 17 simulator, iOS 26.5, Xcode 26.5, this MacBook. `xcodegen generate`, then `xcodebuild test -only-testing:BYOTTests CODE_SIGNING_ALLOWED=NO`:

- **BYOTTests: 692 swift-testing tests in 73 suites passed, plus 117 XCTest tests with 8 skipped (live-server) and 0 failed.** This includes `whitespaceTextDrawsNothing` and the `OpenCodeAutomaticModelTests` suite from PR #135.
- UI tests (`BYOTUITests`) were not run. Nothing was checked on a device, and no screenshot of the changed screens was taken.
- `git diff --check` is clean.

## Decisions for Steven

1. **Automatic model: PR #135 or PR #136?** Both answer `AAYJ3gkOlrnf_zpEvM9ChNE`. #135 predicts the model before the first reply from config, agent and provider defaults (what OpenCode's web app does); #136 names the model the last reply ran on. This branch carries #135. Merge one and close the other, or combine (#136's wording after the first reply).
2. **Merge the 1.0.44 stack into `main`.** The App Store build comes from PR #129, and #134 sits on it. `main` is a version behind the store, so a build cut from `main` would undo both fixes.
3. **Where was 1.0.45 built from?** Push that ref, and its release record, so the next audit can diff against it.
4. **`AAqE8eljRs3pWq5_qSfEZ0I` / `AL-iOayl1hthD-usBql8OKE`** still need the iOS 27 device check that 1.0.33 asked for: new session, one-line prompt, watch the first reply through three tool steps.

## All submissions

| Date (UTC) | Submission | Report | Status | Evidence |
| --- | --- | --- | --- | --- |
| 2026-11-25 | `AAYJ3gkOlrnf_zpEvM9ChNE` | With Automatic selected (OpenCode Go plan), name the model the server will actually use, as OpenCode's web app does | IMPLEMENTED here | Ported PR #135 (`224468e`, staged): picker and composer say `Automatic · <model>`, resolved in the server's own order (v2 session → agent → config `model` → first available; v1 agent → last user model → config → first connected provider's default). `OpenCodeAutomaticModelTests`. PR #136 (`6676651`, branch `tf-feedback/20261125-byot`) is a competing, smaller fix for the same report; see Decisions. |
| 2026-11-23 | `AMpP1fBN8wzsj2qZ2Ai94so` | Three working indicators at once on a running turn | DONE (base) | `f1a5207` (PR #134, not on `main`): one status line at the end of the transcript (`Working for 7m 8s`), header shows only idle/connection states, context ring moves to the usage sheet, a tool run shows its glyph only while folded. `headerLeavesWorkingToStatusLine`. |
| 2026-11-23 | `ACcetZD227lYVBerP72GSVM` | Keep following the bottom until the reader scrolls back | DONE (base) | 1.0.43 (`#128`, on `main`) made following the reader's choice; 1.0.44 `a4cb84b` (PR #129, not on `main`, shipped to the App Store) fixed the inset measurement and the lazy-stack hang. `followsUntilReaderScrollsBack`, `testLiveTurnFollowsUntilReaderScrollsBack`, `testRestingInsideARunningTurnSettles`. |
| 2026-10-19 | `AJd8dKpVdvbuffcbZ2FQRa0` | Every session row read Status unavailable | DONE | 1.0.36 `58693bf`: rows say Connecting until the server answers. `savedSessionsAwaitStatus`. |
| 2026-10-06 | `AAqE8eljRs3pWq5_qSfEZ0I` | Blank space above the first message while streaming | DONE (device check pending) | 1.0.33 `12d4876` + `a258b08` (`emptyMessagesTakeNoRow`); not reproduced on the iOS 26.5 simulator, iOS 27 device confirmation still outstanding. This run also stops whitespace-only text parts from taking a row (see `AKKKHLpgDKdb`). |
| 2026-10-06 | `AEk0EYWkKW0QGxg8A34z3r0` | Loading spinner sat oddly between microphone and send | DONE | 1.0.33 `9d4f0bc` (composer spinner removed), `d5a393a` (header names Reconnecting/Connecting). `testUnknownStatusShowsNoComposerSpinner`. |
| 2026-09-29 | `AL-iOayl1hthD-usBql8OKE` | An empty block moved in and out on load | DONE (device check pending) | Same change as `AAqE8eljRs3p` (1.0.33). |
| 2026-09-25 | `AKWY7o8vHhCEjrJIhzCg0sM` | Odd rendering on a slow connection | DONE | 1.0.33 `afe3ea0` + `a492714`. `OpenCodeTranscriptLoadingTests`, `testSlowTranscriptHasOneCenteredLoadingState`. |
| 2026-09-21 | `AHDMiKT6k_HpVW45LJ2zTHU` | Empty-session label wrapped one letter per line | DONE | 1.0.29 (`95bc946`), [1.0.29 record](releases/1.0.29/README.md). |
| 2026-09-15 | `AKKKHLpgDKdbfusZeotHt7Y` | The prompt pill drew empty | IMPLEMENTED here (cause not reproduced) | 1.0.23 could not reproduce it. The screenshot's pill is padding only (about 32×20 pt), which is what current code draws for a prompt whose only visible part is whitespace text: `AgentMarkdownParser` returns no blocks for it. `OpenCodeTranscriptLayout.isVisible` now drops text and reasoning that is only whitespace, so neither an empty pill nor an empty reply slot is drawn. `whitespaceTextDrawsNothing`. If the server really lost the prompt text, the turn now shows no pill rather than an empty one. |
| 2026-09-15 | `AL92ozHEMfBSiCvNBmFR3KQ` | Use icons so the controls fit the composer | DONE | 1.0.33 `aee3866`. `testComposerKnobsFitWithLongModelNameShellAndDictation`. |
| 2026-09-15 | `AJvs6pGkEt5k3xS1gTpvmDI` | No blue spinner in the composer | DONE | 1.0.33 `9d4f0bc`, `7a133f6`. |
| 2026-09-15 | `AOZmN-SID8Bh11kUI4sRAT0` | Collapse the composer on send, like ChatGPT | DONE | 1.0.21, [record](releases/1.0.21/README.md). |
| 2026-09-14 | `AL5ZLFDrP5s2cxxhF8izJ2M` | Word alignment in a transition state | DONE | Same defect as `AHDMiKT6k_Hp`, fixed in 1.0.29. |
| 2026-09-14 | `AP61hUE2AovmmO2zq7no_hg` | Files in the + menu, effort/agent in the same row | DONE | 1.0.21; `testComposerCollapsesToOneRowAndKeepsFilesInTheAddMenu`. |
| 2026-09-14 | `AFLln8T3hkHG3FFblK9JN0k` | Composer controls should not be green | DONE | 1.0.20 `5a9591e`, 1.0.21. |
| 2026-09-14 | `ANHjl_nrRmGWquE3aMFaR6w` | Menu icon neutral, not green | DONE | `5a9591e`; `neutralInteractionColors`. |
| 2026-09-14 | `AHwZujtTEgWM5VoXJrN0T-I` | One top-right menu with server actions under Settings | DONE | 1.0.33 `487a819`; `testRootHasOneTopRightMenu`. |
| 2026-09-14 | `AFYHRmAVeK5fOtdHnURLf6Q` | Neutral glass instead of stateful green | DONE | `5a9591e`, 1.0.33 `7a9e7d3`; `selectedServerChipIsNeutral`. |
| 2026-09-12 | `AIAoHtnG8Ldw4SfpRhItoTo` | Files beside the agent control, one row | DONE | 1.0.18/1.0.21 (`a4d2fa8`, `8b1b64c`). |
| 2026-09-11 | `ADcvz92lIc8hFr5KPFZq-Hk` | Search at the bottom beside compose | DONE | 1.0.15 `d081b14`. |
| 2026-09-11 | `ADTarIsuo0awzMqBkovv7XA` | Server menu selection alignment | DONE | [September audit](testflight-feedback-audit.md) #1; code and tests still on the base. |
| 2026-09-11 | `AFxMuB4Mnoo3XLwDqB1fpE4` | Attachment preview | DONE | [September audit](testflight-feedback-audit.md) #2; code and tests still on the base. |
| 2026-09-11 | `AKkGDbj875uwPDWpzvZrbrk` | Composer organization | DONE | [September audit](testflight-feedback-audit.md) #3; code and tests still on the base. |
| 2026-09-09 | `APT6N1smb-9vXxdyLccufMM` | Lowercase name and consistent brand font | DONE | [September audit](testflight-feedback-audit.md) #4; code and tests still on the base. |
| 2026-09-09 | `ACeLM70lnaQP34bA5X0e_I0` | Search and compose on the same bottom row | DONE | [September audit](testflight-feedback-audit.md) #5; code and tests still on the base. |
| 2026-09-08 | `ABcgbfTZ_z23FVUZPMUnYQM` | Server bar and optional project grouping/sorts | DONE | [September audit](testflight-feedback-audit.md) #6; code and tests still on the base. |
| 2026-09-08 | `AJdDjrxl4r4FFpJ646T_ZBU` | Meaningful session state and recency | DONE | [September audit](testflight-feedback-audit.md) #7; code and tests still on the base. |
| 2026-09-07 | `ADZMRhL_G2pzzGcReIy7Hrs` | Light/dark contrast | DONE | [September audit](testflight-feedback-audit.md) #8; code and tests still on the base. |
| 2026-09-01 | `ANy3NA4eHNR2IR5fHp0S56U` | Stalled session recovery | DONE | [September audit](testflight-feedback-audit.md) #9; code and tests still on the base. |
| 2026-08-21 | `AMwMUX6Thn-FOxvFvbZQ6oA` | Left-aligned model selector in composer | DONE | [September audit](testflight-feedback-audit.md) #10; code and tests still on the base. |
| 2026-08-20 | `ABvo_tDyM9LU6hFb4L2H0EM` | Remove separate queue-next hint | DONE | [September audit](testflight-feedback-audit.md) #11; code and tests still on the base. |
| 2026-08-20 | `AOl58SQ35AcwotHzXliER0E` | Pictures and file context | DONE | [September audit](testflight-feedback-audit.md) #12; code and tests still on the base. |
| 2026-08-19 | `ABj8ESnYEkZFWD_VLrITugg` | Use byot branding instead of OpenCode as the app name | DONE | [September audit](testflight-feedback-audit.md) #13; code and tests still on the base. |
| 2026-08-19 | `AJoXZ3goD2B66PlAURTHMW8` | New chat with inline server/project selectors | DONE | [September audit](testflight-feedback-audit.md) #14; code and tests still on the base. |
| 2026-08-19 | `AF1q2jnxGSHgwCkbNlBp_Cg` | Edit saved server shows saved fields | DONE | [September audit](testflight-feedback-audit.md) #15; code and tests still on the base. |
| 2026-08-19 | `ABCr_LeQPU1gs9Ps8kk2JhY` | Windows connection invalid response | DONE | [September audit](testflight-feedback-audit.md) #16; code and tests still on the base. |
| 2026-08-18 | `ANgdL769-A-59GglGvBzN98` | Conversation errors visible in session list | DONE | [September audit](testflight-feedback-audit.md) #17; code and tests still on the base. |
| 2026-08-18 | `AABmkFjmRxi7p9YEo0hLHxA` | Remember model per server | DONE | [September audit](testflight-feedback-audit.md) #18; code and tests still on the base. |
| 2026-08-08 | `APQgkyLMrRTnliVQ3CleJ3s` | Add project option | DONE | [September audit](testflight-feedback-audit.md) #19; code and tests still on the base. |
| 2026-08-07 | `AKsDpgSZ-qESsnUFtrQ0s78` | Progressive loading without slow server blocking | DONE | [September audit](testflight-feedback-audit.md) #20; code and tests still on the base. |
| 2026-08-07 | `AJ_1RzAN0eTwQSmWi5NHhyk` | Stop current turn | DONE | [September audit](testflight-feedback-audit.md) #21; code and tests still on the base. |
| 2026-08-03 | `ALuK6Dbfqxcyi8191d8B-ds` | Stop then queue or steer | DONE | [September audit](testflight-feedback-audit.md) #22; code and tests still on the base. |
| 2026-08-03 | `AHuJJMHaMpxabA97_9kGLNQ` | One coherent composer like Codex | DONE | [September audit](testflight-feedback-audit.md) #23; code and tests still on the base. |
| 2026-08-03 | `APEnpr9JThVSrJB-4Y_qNTA` | Replace jumbled working copy with activity animation | DONE | [September audit](testflight-feedback-audit.md) #24; code and tests still on the base. |
| 2026-08-03 | `APEBKK3RlGPEpg2h6HZPb10` | Remove disabled Agents tab, flatten server navigation | DONE | [September audit](testflight-feedback-audit.md) #25; code and tests still on the base. |
| 2026-08-03 | `AAzlxpHgmMvPpF7WQ29Pkm4` | Concise thinking label | DONE | [September audit](testflight-feedback-audit.md) #26; code and tests still on the base. |
| 2026-08-03 | `AH3IjzlY-QR_Zzipws_Wnn4` | Clarify target server for new sessions | DONE | [September audit](testflight-feedback-audit.md) #27; code and tests still on the base. |
| 2026-08-02 | `AKRPHq-WEUR2ue77WJwcITQ` | Readable tool blocks | DONE | [September audit](testflight-feedback-audit.md) #28; code and tests still on the base. |
| 2026-08-02 | `ADl1g_JBVzh0UpjnTTbJpyQ` | Remove old bottom tabs and flatten navigation | DONE | [September audit](testflight-feedback-audit.md) #29; code and tests still on the base. |
| 2026-08-02 | `AF6hJ3zFCm2mLLfiLHB2VWE` | Queue messages sent during work | DONE | [September audit](testflight-feedback-audit.md) #30; code and tests still on the base. |
| 2026-07-31 | `AJSGR-rw8-9eAp9VG1YXOL0` | Broken retry label / state | DONE | [September audit](testflight-feedback-audit.md) #31; code and tests still on the base. |
| 2026-07-21 | `AJMOJeKDyEmB3oX3-AfAU2g` | Edit created native agent | OBSOLETE | [September audit](testflight-feedback-audit.md) #32: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-07-21 | `AGqUvtLdq1mXt4dC_x-yMzs` | Missing first user message in hosted Qwen chat | OBSOLETE | [September audit](testflight-feedback-audit.md) #33: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-07-21 | `AARaNswiqFKYd1vOiNbDoOk` | Qwen hosted-agent initial conversation | OBSOLETE | [September audit](testflight-feedback-audit.md) #34: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-07-17 | `AHRpBW6OQ9h2sr94ZjFY5Cs` | Provider icons and alignment in New agent form | OBSOLETE | [September audit](testflight-feedback-audit.md) #35: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-07-17 | `ABdGhpPPz-SXJFRh_wl3_YU` | Ready but first hosted-agent message missing | OBSOLETE | [September audit](testflight-feedback-audit.md) #36: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-07-15 | `AJs_L01_rULwz7RyHfrHKgs` (crash) | Voice input crashed (crash report) | OBSOLETE | `EXC_BREAKPOINT` / `_dispatch_assert_queue_fail` in the removed 0.1.x `AgentVoiceInputController.requestPermissions`. Current dictation (`OpenCodeSpeechDictationEngine`) creates its permission and recognizer callbacks `nonisolated`, off the main actor. |
| 2026-07-14 | `APqAcbXKVt7MNKw63rvCUJw` (crash) | Voice input crashed (crash report) | OBSOLETE | `EXC_BREAKPOINT` / `_dispatch_assert_queue_fail` in the removed 0.1.x `AgentVoiceInputController.requestPermissions`. Current dictation (`OpenCodeSpeechDictationEngine`) creates its permission and recognizer callbacks `nonisolated`, off the main actor. |
| 2026-07-09 | `AJZeysbbsDrSdsUyggsXHoo` | Hosted-agent sent messages missing | OBSOLETE | [September audit](testflight-feedback-audit.md) #37: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-07-08 | `ALyfMvC4h0zyx3H9xGuH_x0` | Sign-in required after authentication | OBSOLETE | [September audit](testflight-feedback-audit.md) #38: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-07-08 | `AIaXizpIgX6-L9jGCQ9lR4k` | Legacy chat layout alignment | OBSOLETE | [September audit](testflight-feedback-audit.md) #39: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-07-08 | `AO35nflBAlyN0eCbvAPLDoo` | Model picker floating over legacy home | OBSOLETE | [September audit](testflight-feedback-audit.md) #40: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-06-30 | `AE1-t6RjEdGxc6bwtxwbwD4` | Flue connection error | OBSOLETE | [September audit](testflight-feedback-audit.md) #41: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-06-30 | `AFSXfQ14ipM8xrUc7MPIQBM` | Flue client failure | OBSOLETE | [September audit](testflight-feedback-audit.md) #42: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-06-30 | `AOvYeT_RCM0y-XVw_kzpzr8` | Legacy agent data format error | OBSOLETE | [September audit](testflight-feedback-audit.md) #43: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-06-26 | `AC31sADby7KpLewqBjOptpk` | Legacy data decoding regression | OBSOLETE | [September audit](testflight-feedback-audit.md) #44: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-06-24 | `ANbwGZDQkBY9eBRFI_fA0uM` | Hosted agent voice milestone announcements | OBSOLETE | [September audit](testflight-feedback-audit.md) #45: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-06-23 | `AMyZb5xpF5C9tlYdRTvrKgQ` | Animated loading ellipsis | DONE | [September audit](testflight-feedback-audit.md) #46; code and tests still on the base. |
| 2026-06-22 | `AJNb3YOVywXL2pN00xmdqvg` | Hosted agent publishing failure | OBSOLETE | [September audit](testflight-feedback-audit.md) #47: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-06-22 | `ADQWLH7Nyvr46pU2KoWP0I8` | Hosted-agent webpage cards and avatars | OBSOLETE | [September audit](testflight-feedback-audit.md) #48: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-06-22 | `AEdJSFXnKQMvpzJNXMt1U2E` | Sticky navigation layout | DONE | [September audit](testflight-feedback-audit.md) #49; code and tests still on the base. |
| 2026-06-22 | `AHLtJhg5rsukWXUB5JuMjSQ` | Hosted HTML worker artifact viewer | OBSOLETE | [September audit](testflight-feedback-audit.md) #50: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-06-21 | `AIQVCK8mBDwrzpRq4uE0OQk` | Keyboard dismissal and workspace tool output | DONE | [September audit](testflight-feedback-audit.md) #51; code and tests still on the base. |
| 2026-06-21 | `AHjqVb23zLPAGrQSnNj97uo` | Hosted Kimi tool-call protocol parsing | OBSOLETE | [September audit](testflight-feedback-audit.md) #52: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-06-21 | `ALkFOHj1J8EW8B-CnDA3L2E` | Optimistic user message and duplicate loading replies | OBSOLETE | [September audit](testflight-feedback-audit.md) #53: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-06-20 | `AOsrpdW13z7h4AIkgla0FB0` | Repeated early sign-in issue | OBSOLETE | [September audit](testflight-feedback-audit.md) #54: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
| 2026-06-20 | `AJx7Bta1cG48-Uz_MLKXBRQ` | Apple sign-in error | OBSOLETE | [September audit](testflight-feedback-audit.md) #55: screenshot is the removed hosted-agent / Flue / Apple sign-in app; no such flow in the current client. |
