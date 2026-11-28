---
title: Chat Composer component contract
description: Current draft, attachment tray, send, typing, accessibility, platform and failure contract for the Firstlight Chat Composer.
status: current
audience: maintainer
sources:
  - Constitution.md
  - spec/designs/2026-11-28-firstlight-chat-design.md
  - spec/components/text-area.md
  - spec/components/media.md
  - docs/components/chat-composer.md
  - nativephp.json
  - src/Elements/ChatComposer.php
  - src/Components/ChatComposer.php
  - src/Media/MediaStorage.php
  - resources/ios/ChatComposerControl.swift
  - resources/ios/ChatComposerRenderer.swift
  - resources/android/ChatComposerControl.kt
  - resources/android/ChatComposerRenderer.kt
  - tests/Feature/ChatComposerElementTest.php
  - tests/ios/ChatComposerSnapshotTests.swift
  - tests/android/src/test/kotlin/dev/firstlightui/plugins/firstlight_ui/ui/ChatComposerTest.kt
---

# Chat Composer Component Contract

## Purpose and state class

`<firstlight:chat-composer>` is the message input for a chat screen: a field
that grows as the person types, an attach button, a removable tray of
pending files, and a send button. It is hosted in `<native:bottom-bar>`,
which keeps it above the keyboard; the composer owns no keyboard avoidance.

The draft is **focused text**, as on Text Area. The tray is
**server-authoritative**: PHP commits each pick and publishes the tray.

## Public API

[`docs/components/chat-composer.md`](../../docs/components/chat-composer.md)
holds the user-facing prop and event tables. The contract invariants are:

- `label` is required. `value` / `native:model` takes the standard `live`,
  `blur`, `lazy` and `debounce` modes.
- `attachments` is a list of at most 10 `MediaValue`s.
- `attach` is any of `photos`, `camera` and `files`; absent hides the
  button, and one source opens directly. `attach` requires `@attach`.
- `max-lines` is a positive integer, defaulting to 6.
- `disabled` is a strict boolean that disables typing, attach, remove and
  send.
- `disk` and `directory` are rejected: `@attach` receives the temporary path
  and the screen commits it with `MediaStorage::commit()`.

## Editing, sending and the tray

- Typing, selection and composition stay native while focused. A
  publication never replaces text typed after the last sync.
- Send is enabled when the native draft has non-whitespace text or the tray
  has an attachment, and not while disabled. Native code flushes the draft
  to `native:model` before the send press, whatever the sync mode, so PHP
  reads the text it is sending.
- A publication that clears a sent draft clears the field even while it
  keeps focus, unless typing has moved on since the last sync.
- `@attach` fires once per picked file, in pick order, with the temporary
  absolute path. Photos are stored as JPEG; picked files are copied to the
  app's temporary directory first.
- `@removeAttachment` is registered once per tray item with its index
  appended. The tile hides until the next publication.
- `@typing` is a plain press at most once every 3 seconds while the person
  edits a non-empty draft.
- `KeepsDrafts` keeps the draft text, not the tray.

## Accessibility

The field uses `label` as its accessible name, with optional `a11y-hint`.
Attach, Send and each tray item's Remove are labelled buttons meeting
44 pt / 48 dp. Send, Attach, Remove, Photo Library, Camera and Browse Files
are package chrome strings.

## Theming

The field, tray and buttons use `NativeUITheme` tokens. The composer has no
colour or shape props.

## Native expression

- **iOS**: a vertical-axis SwiftUI `TextField` with `lineLimit(1...max)`,
  plain style inside an 18 pt rounded border; a `Menu` of
  sources; PhotosPicker for up to 10 photos, the system camera and
  `fileImporter` for several files; the `arrow.up.circle.fill` send symbol.
- **Android**: a Material 3 `OutlinedTextField` with `maxLines`; a bottom
  sheet of sources; the system photo picker (`PickVisualMedia.ImageOnly`,
  up to 10), `TakePicture` and `OpenDocument`; a filled icon send button.
  Pending picks show placeholder tiles until PHP publishes.

## Differences from the design

- Android offers sources in a bottom sheet, matching Media, rather than a
  menu.
- iOS does not yet show placeholder tiles for pending picks; Android does.

## Failure behaviour

The composer fails before publication for: a missing `label`; unknown
`attach` sources, or `attach` without `@attach`; `disk` or `directory`;
`attachments` that aren't `MediaValue`s or number more than 10; a
`max-lines` below 1; a non-boolean `disabled`; and `@submit` or `@press`.
