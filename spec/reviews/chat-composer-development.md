---
title: Chat Composer development review
description: Constitutional review of the Firstlight Chat Composer contract, paired native renderers, tests, showcase fixtures, and outstanding runtime evidence.
status: blocked
audience: maintainer
sources:
  - Constitution.md
  - spec/components/chat-composer.md
  - spec/designs/2026-11-28-firstlight-chat-design.md
  - docs/components/chat-composer.md
  - nativephp.json
  - src/Elements/ChatComposer.php
  - src/Components/ChatComposer.php
  - resources/ios/ChatComposerControl.swift
  - resources/ios/ChatComposerRenderer.swift
  - resources/android/ChatComposerControl.kt
  - resources/android/ChatComposerRenderer.kt
  - tests/Feature/ChatComposerElementTest.php
  - tests/ios/ChatComposerSnapshotTests.swift
  - tests/android/src/test/kotlin/dev/firstlightui/plugins/firstlight_ui/ui/ChatComposerTest.kt
  - docs/screenshots/chat-composer/ios-light.png
  - docs/screenshots/chat-composer/ios-dark.png
  - docs/screenshots/chat-composer/android-light.png
  - docs/screenshots/chat-composer/android-dark.png
---

# Chat Composer Development Review

Reviewed on 2026-11-28 against the same package and showcase working trees as
the [Chat development review](chat-development.md).

**Implementation verdict:** PASS

**Development verdict:** BLOCKED

**Component-release verdict:** BLOCKED

The contract, paired renderers, manifest registration, tests and docs pass.
Development stays blocked on live picker, camera and file observation,
VoiceOver and TalkBack, physical-device evidence, iOS pending-pick tiles and
maintainer approval of the documentation matrix.

## Constitutional review

| Article | Verdict | Evidence |
| --- | --- | --- |
| I. SuperNative first | PASS | Firstlight-owned renderers registered in `nativephp.json`; the draft uses the standard text-change sync and picks reuse Media's temporary-path convention. `bin/check-component ChatComposer --development` passes. |
| II. Familiar and coherent APIs | PASS | `native:model` with Text Area's sync modes; `@attach` mirrors Media's `@change`; `disk` and `directory` are rejected in favour of `MediaStorage::commit()` (`tests/Feature/ChatComposerElementTest.php`). |
| III. Stable values and predictable state | PASS | Focused text: native buffer and selection survive publications, a sent draft clears while focused, and the draft is flushed before Send ("a sent draft clears while focused, but new typing survives the publication" on both platforms). The tray is server-authoritative; removals hide only until the next publication. `@typing` is throttled to once every 3 seconds. |
| IV. Equal platform quality | BLOCKED | Matching behaviour tests on both platforms and Showcase builds on both. iOS has no placeholder tiles for pending picks; Android has. Live photo library, camera and file picks and physical-device rows are open. |
| V. Native expression over pixel parity | PASS | iOS: vertical `TextField`, source `Menu`, PhotosPicker, `fileImporter`. Android: `OutlinedTextField`, source bottom sheet, `PickVisualMedia.ImageOnly`, `TakePicture`, `OpenDocument`. |
| VI. Accessibility is correctness | BLOCKED | Labelled field, Attach, Send and Remove with 44 pt / 48 dp targets. Live VoiceOver and TalkBack, Dynamic Type and RTL are not recorded. |
| VII. System-first theming | PASS | `NativeUITheme` tokens only; no colour or shape props. |
| VIII. Small, proven expansion | PASS | The composer adds attachments and send semantics that Text Area lacks, and leaves keyboard avoidance to `<native:bottom-bar>`. |
| IX. Evidence-based quality | BLOCKED | Automated suites pass, as listed in the Chat review; docs matrix approval, interaction, accessibility and device evidence are outstanding. |
| X. Public alpha stewardship | BLOCKED | No tag, publication or version is authorised. |
| XI. Skills enforce the constitution | PASS | Same workflows as Chat. |

Article XII is not applicable.

The documentation matrix was captured with the Chat matrix in one guarded batch; see
the [Chat development review](chat-development.md#passing-evidence). The capture
caught an Android tray defect, which is fixed: the remove badge was clipped by
Material's `IconButton` and the file name was cut off without an ellipsis.

## Outstanding development blockers

- Maintainer approval of
  `docs/screenshots/chat-composer/{ios,android}-{light,dark}.png`
- Pending-pick placeholder tiles on iOS
- Live photo library, camera and file picks, Remove, Send with attachments
  only, and disabled state on both platforms
- VoiceOver and TalkBack naming and focus order
- Physical-device rows on both platforms

## Component-release blockers

- Every development blocker above
- Release-mode capture from clean revisions, recorded in
  `spec/reviews/chat-composer-alpha.md`
