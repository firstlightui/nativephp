---
title: Chat component contract
description: Current message, attachment, receipt, windowing, event, accessibility, platform and failure contract for the Firstlight Chat transcript.
status: current
audience: maintainer
sources:
  - Constitution.md
  - spec/designs/2026-11-28-firstlight-chat-design.md
  - docs/components/chat.md
  - nativephp.json
  - src/Elements/Chat.php
  - src/Components/Chat.php
  - src/Support/CallbackExpression.php
  - resources/ios/ChatControl.swift
  - resources/ios/ChatRenderer.swift
  - resources/android/ChatControl.kt
  - resources/android/ChatRenderer.kt
  - tests/Feature/ChatElementTest.php
  - tests/ios/ChatSnapshotTests.swift
  - tests/android/src/test/kotlin/dev/firstlightui/plugins/firstlight_ui/ui/ChatTest.kt
---

# Chat Component Contract

## Purpose and state class

`<firstlight:chat>` is a native chat transcript: text, image and file
messages, grouped by author and day, opening at the newest message, with
delivery status, read receipts, a typing row, history loading and an
optional window for long conversations. It is a display-and-action control.
PHP owns every message, attachment and status; Chat displays them and
reports intent by message ID. It has no `native:model`, value, selection or
editing, and rejects `@change`, `@press` and `@submit`.

Chat takes its content as data, not child elements, because native code
keys, groups and diffs rows by message ID. It knows nothing about transport:
sockets, push, sync and storage belong to the app or an optional chat plugin
that consumes this control.

## Public API

[`docs/components/chat.md`](../../docs/components/chat.md) holds the
user-facing prop, message, attachment and event tables. The contract
invariants are:

- `messages`, `me` and `label` are required. Messages are oldest first by
  `sent-at`, with unique non-empty `id`s, and need a `body`, attachments, or
  both. A publication carries at most 500 messages.
- `status` (`sending`, `sent`, `delivered`, `read`, `failed`) and `read-by`
  are outgoing only. Only the newest outgoing message shows its status
  line; a `failed` message always shows "Not sent" with Try again.
- `ticks` (default `false`) draws a tick beside every outgoing message whose
  `status` is `sent` (one grey), `delivered` (two grey) or `read` (two in the
  theme primary). PHP resolves it into each message's `tick` and
  `tick_label` wire keys; `sending` and `failed` get none. Opt-in so apps on
  1.3.0-beta5 and earlier keep their look until they publish per-message
  statuses.
- A long press anywhere on a bubble, including its image tiles and file
  rows, opens the message menu; a tap on an image or file still opens it.
- Attachments: at most 10 per message, `kind` `image` or `file`, unique `id`
  within the message, and a `MediaValue`, absolute local path, or (images
  only) `https://` source. A file may omit its source; opening it asks PHP
  with `@openAttachment`.
- `actions`: at most 4 authored actions, each a label or `label` plus
  `destructive` and `icon` (with `-ios` / `-android` overrides). Copy is
  built in for messages with a body.
- `scroll-to` scrolls when its value changes, never while it stays the same,
  and must name a published message.
- Windowed mode takes `count`, `window-from` and `window-to` together, with a
  `messages` slice exactly the window's size, and follows
  `native:virtual-list`'s window contract.

## Read receipts

Approved by wojt on 2026-11-28. The control never computes receipts: the app
sets `status` and `read-by` on the newest outgoing message from its server's
read cursors. One reader reads "Read by Sam", two "Read by Sam and Alex", and
three or more "Read by Sam and 2 others". Older messages carry neither
unless the chat draws `ticks`, which reads each message's own `status`.

## Events and wire format

NativePHP passes a TEXT_CHANGE event's text as the first argument after the
expression's own arguments, so IDs travel as event text with no core change.

| Event | Registration | Handler receives |
| --- | --- | --- |
| `@read` | as written | the newest fully visible incoming message ID, deduplicated natively, at most once a second, only in the foreground |
| `@retry` | as written | a `failed` message ID |
| `@action` | once per action key, key appended with `CallbackExpression::appendValue` | `($key, $id)` |
| `@openAttachment` | once per source-less file, message ID appended | `($messageId, $attachmentId)` |
| `@loadOlder` | plain press | nothing; once per publication while `has-older` is true |
| `@windowChange` | core's `virtual_window` kind | `($from, $to)` |

Programmatic publications never emit events. `@read` resets when the
published messages no longer contain the last reported ID.

## Scrolling and long chats

- Opening shows the newest message with no visible scroll.
- At the bottom, new messages keep the transcript pinned. Scrolled up, the
  position holds and a New messages pill counts arrivals. A new outgoing
  message always scrolls to the bottom.
- Older messages published above keep the reader's position, anchored on
  message ID.
- A changed message updates its row in place; given `width` and `height`, a
  loading image doesn't move neighbouring rows.
- In windowed mode, rows outside the window are placeholders at the height
  last measured for that ID (or an estimate), hidden from assistive
  technology. Status shows only while the window reaches the newest message.
- Scrolling down dismisses the keyboard interactively.

## Accessibility

Each message is one element: "You" or the author name, the body, attachments
("2 photos", or the file's name and size), the time, and for the newest
outgoing message its status line, or for another ticked message its tick
status ("Delivered"). Copy, authored actions, Try again and Open are
accessibility actions. Day separators are headings. When the reader is at
the bottom, an arriving message is announced politely (`chatSpokenArrival`
on Android); the typing row is announced once when it appears. The typing
dots stop under Reduce Motion. Targets meet 44 pt / 48 dp.

## Theming

Outgoing bubbles use the theme's primary colour and incoming bubbles its
surface variant, through `NativeUITheme` tokens. Chat has no colour, shape or
bubble-style props.

## Native expression

- **iOS** (minimum 18.2): a SwiftUI `ScrollView` with a `LazyVStack` keyed by
  message ID, `defaultScrollAnchor(.bottom)`, `scrollPosition(id:)`, a
  system `contextMenu`, a `fullScreenCover` pager for photos and Quick Look
  for files. The typing indicator is the `ellipsis` SF Symbol with an
  iterative variable-colour symbol effect.
- **Android**: a Material 3 `LazyColumn` with `reverseLayout = true` keyed by
  message ID, a `DropdownMenu` anchored on the bubble, a `HorizontalPager`
  dialog for photos, and `ACTION_VIEW` through the host FileProvider for
  files.

Neither platform uses a WebView or Mobile UI's list.

## Differences from the design

- Bubbles use the theme's primary colour, not its accent.
- A tap shows a message's time on both platforms.

## Failure behaviour

Chat fails before publication for: a missing `me` or `label`; non-list or
more than 500 messages; a message without `id`, `author` or a parsable
`sent-at`, or with neither body nor attachments; duplicate IDs or
out-of-order messages; `status` or `read-by` on an incoming message, or an
unknown status; more than 10 attachments, an unknown `kind`, an invalid
source, a remote file URL, duplicate attachment IDs or `progress` outside 0
to 1; more than 4 actions, a blank action label or an unknown message action
key; a partial or out-of-range window, a slice of the wrong size, or
`@windowChange` without a window; and a `scroll-to` that isn't published.

## Not in this control

Real-time connections, typing whispers, presence, push, badges, uploads and
downloads, unread counts and read cursors belong to the app or an optional
chat plugin. Video and voice messages come later.
