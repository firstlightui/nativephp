---
title: Chat development review
description: Constitutional review of the Firstlight Chat transcript contract, paired native renderers, tests, showcase fixtures, and outstanding runtime evidence.
status: blocked
audience: maintainer
sources:
  - Constitution.md
  - spec/components/chat.md
  - spec/designs/2026-11-28-firstlight-chat-design.md
  - docs/components/chat.md
  - nativephp.json
  - src/Elements/Chat.php
  - src/Components/Chat.php
  - src/FirstlightTagPrecompiler.php
  - resources/ios/ChatControl.swift
  - resources/ios/ChatRenderer.swift
  - resources/android/ChatControl.kt
  - resources/android/ChatRenderer.kt
  - tests/Feature/ChatElementTest.php
  - tests/ios/ChatSnapshotTests.swift
  - tests/android/src/test/kotlin/dev/firstlightui/plugins/firstlight_ui/ui/ChatTest.kt
  - docs/screenshots/chat/ios-light.png
  - docs/screenshots/chat/ios-dark.png
  - docs/screenshots/chat/android-light.png
  - docs/screenshots/chat/android-dark.png
---

# Chat Development Review

Reviewed on 2026-11-28 against the uncommitted package working tree on top of
`99f53e8d4d0a9da36b0af5c3fcff0883a727142b` (`main`) and the uncommitted
showcase working tree on top of `3d3b775faa123f003a0938c04fda775dadf5ad6d`.

**Implementation verdict:** PASS

**Development verdict:** BLOCKED

**Component-release verdict:** BLOCKED

The contract, paired Firstlight renderers, manifest registration, precompiler
support, package and showcase tests, documentation and structural checks
pass. Development stays blocked on VoiceOver and TalkBack, Android TalkBack
traversal order with the reversed layout, physical-device evidence, a review
of the new chrome translations, and maintainer approval of the documentation
matrix.

## Constitutional review

| Article | Verdict | Evidence |
| --- | --- | --- |
| I. SuperNative first | PASS | An EDGE element with Firstlight-owned SwiftUI and Compose renderers registered in `nativephp.json` with `element_events`. IDs travel as TEXT_CHANGE text through the standard callback path; no WebView, bridge function, generated-host edit or core change. `bin/check-component Chat --development` passes. |
| II. Familiar and coherent APIs | PASS | Data-driven messages like Reorder List; `@read`, `@retry`, `@action`, `@openAttachment`, `@loadOlder` and `@windowChange` follow existing callback shapes, and windowed mode reuses `native:virtual-list`'s contract and core's `virtual_window` kind. `tests/Feature/ChatElementTest.php` (12 cases) enforces the public API and rejects `@change`, `@press` and `@submit`. |
| III. Stable values and predictable state | PASS | Display-and-action: PHP owns every message and status. Rows are keyed by message ID; programmatic publications emit nothing; `@read` is deduplicated natively and `@loadOlder` fires once per publication (`ChatTest.kt` and `ChatSnapshotTests.swift`, 12 behaviour tests each). |
| IV. Equal platform quality | BLOCKED | Matching behaviour tests on both platforms; the Showcase builds and runs on the iOS 27.0 simulator and the Android release APK builds. An XCUITest flick through Long Chat (5,000 messages, window of 120) changed the window 7 times with no jumps. Physical-device rows are open. |
| V. Native expression over pixel parity | PASS | iOS: bottom-anchored `LazyVStack`, system context menu, Quick Look, `ellipsis` symbol effect. Android: reversed `LazyColumn`, Material dropdown, FileProvider `ACTION_VIEW`, Material pager. |
| VI. Accessibility is correctness | BLOCKED | Each message is one element with accessibility actions for Copy, authored actions, Try again and Open; arrival and typing announcements; Reduce Motion stops the typing dots (iOS clips with and without Reduce Motion). Live VoiceOver and TalkBack, TalkBack order with `reverseLayout`, Dynamic Type, contrast and RTL are not recorded. |
| VII. System-first theming | PASS | Colours come from `NativeUITheme` tokens (primary for outgoing, surface variant for incoming); no colour or shape props. |
| VIII. Small, proven expansion | PASS | One transcript tag passes the catalogue boundary test in the design; transport, push and storage stay out of the control. |
| IX. Evidence-based quality | BLOCKED | Automated suites pass (below). The precompiler gap that made `<firstlight:chat>` unparsed was found by the Showcase and is covered by a regression test that fails without the fix. Docs matrix approval, accessibility and device evidence are outstanding. |
| X. Public alpha stewardship | BLOCKED | No tag, publication or version is authorised; the CHANGELOG entry is under Unreleased. |
| XI. Skills enforce the constitution | PASS | The create, iOS and Android component, documentation, screenshot and review workflows were applied. |

Article XII is not applicable.

## Passing evidence

```text
vendor/bin/pest --compact
PASS — 1813 passed, 9 skipped, 1 deprecation

bin/check-component Chat --development
PASS

bin/check-docs --development
PASS

xcodebuild -scheme FirstlightIOSControls -destination 'platform=iOS Simulator,id=<iPhone 17 Pro, iOS 27.0>' test
PASS — 392 tests; Chat snapshots verified with TEST_RUNNER_FIRSTLIGHT_VERIFY_CHAT_SNAPSHOTS=1

tests/android/gradlew -p tests/android testDebugUnitTest
PASS — 425 tests (ButtonLargeTextTest timed out once under load and passed on rerun)

showcase: php artisan test
PASS — 363 passed

showcase: php artisan native:plugin:validate <package>
PASS with the existing Haptics warnings, which predate Chat

bin/capture-doc-screenshot-batch Chat ChatComposer --showcase=<showcase> --ios=C2AB68C3-3ED0-4BAE-B081-6C636C670145 --android=emulator-5584
PASS (development mode, exit 0) on the Mac mini: iPhone 17 Pro Simulator iOS 27.0 and
emulator AVD EventCheck_API_37 (Android 17, API 37), from package 7a37085 and showcase
e1e0490 plus the uncommitted Chat work. Third run; the first two were rejected for a
Chat fixture taller than one screen and a clipped Android tray badge, both fixed.
```

## Showcase coverage

`/components/chat` exercises every event: read, load older, retry, actions,
open attachment, typing and the composer. `/components/chat-long` holds
5,000 messages in windowed mode. `/captures/chat` is the documentation
fixture.

## Outstanding development blockers

- Maintainer approval of `docs/screenshots/chat/{ios,android}-{light,dark}.png`
- VoiceOver and TalkBack reading order, actions and announcements; TalkBack
  traversal with `reverseLayout = true`
- Review of the new `chat_*` chrome strings in the nine non-English languages
- Physical-device rows on both platforms, including publication cost at 500
  messages

## Component-release blockers

- Every development blocker above
- Release-mode capture from clean package and showcase revisions, recorded in
  `spec/reviews/chat-alpha.md`
