---
title: Firstlight Chat design
description: Approved contract and native expression for a chat transcript with image and file attachments, and its composer, reporting reads, retries and message actions by message ID.
status: approved
sources:
  - Constitution.md
  - spec/reference/catalogue-boundary.md
  - spec/components/list.md
  - spec/components/media.md
  - spec/components/text-area.md
  - spec/designs/2026-11-21-firstlight-reorder-list-design.md
  - spec/reference/connectivity.md
  - spec/reference/kept-drafts.md
  - spec/reference/package-locale.md
  - src/Support/CallbackExpression.php
  - src/Media/MediaValue.php
  - src/Media/MediaStorage.php
  - vendor/nativephp/mobile/src/Edge/NativeComponent.php
  - vendor/nativephp/mobile-ui/src/Elements/NativeList.php
  - Package.swift
---

# Firstlight Chat Design

Date: 2026-11-28

Status: approved and implemented. The current contracts are
[Chat](../components/chat.md) and [Chat Composer](../components/chat-composer.md),
which record where the implementation differs from this design. On
2026-11-28 wojt decided:

- The chat controls live in Firstlight, not upstream in Mobile UI.
- The transcript tag is `firstlight:chat`.
- The composer is a tag too.
- Messages carry images and files.
- A publication carries at most 500 messages.
- Read receipts work as suggested in [Read receipts](#read-receipts).
- Windowed mode for long chats is in the first release.
- Video and voice messages come later.

## Objective

Give a NativePHP app a chat screen that feels native. The transcript:

- opens at the newest message and stays pinned to the bottom as messages
  arrive;
- loads older history when the reader nears the top, without the transcript
  jumping;
- shows who sent what and when, with images and files, and whether each
  message was delivered and read.

The composer:

- grows as the person types;
- attaches photos, camera shots and files;
- sends.

The controls know nothing about where messages come from. Any app can feed
them from its own backend, socket and push setup. A Firstlight chat plugin, if
one is built, is one consumer and one possible implementation of that
plumbing, not a dependency of the controls.

## Catalogue boundary

Both tags pass the decision test:

1. **Each is a user-facing control with its own semantics.**
   - Chat has messages, authors, attachments, delivery status, reads and
     history.
   - `firstlight:list` adapts Mobile UI's list, and Mobile UI 0.10's
     `native:list` can't open at the bottom, report the top, or keep its
     position when rows are inserted above. It can only `autoScrollTo` an
     index, which jumps.
   - Chat Composer has a send action that depends on whether text or
     attachments are present, plus attachment picking and removal, which Text
     Area doesn't have.
2. **A PHP extension can't express them.** Bottom anchoring, position-keeping
   inserts and the composer's attachment tray are native behaviour.
3. **Neither needs layout or navigation.** Neither needs a layout primitive,
   navigation chrome, a formatter or a schema builder, and neither owns a
   route or keyboard avoidance. The composer is hosted in
   `<native:bottom-bar>`, which already stays above the keyboard.

Like Reorder List, Chat takes its content as data rather than child elements,
because the native side must key, group and diff rows by message ID.

## Chat: public API

```blade
<firstlight:chat
    :messages="$messages"
    me="{{ $userId }}"
    :typing="$typingNames"
    :has-older="$hasOlder"
    :actions="['reply' => 'Reply', 'delete' => ['label' => 'Delete', 'destructive' => true]]"
    @loadOlder="loadOlder"
    @read="markReadUpTo"
    @retry="resend"
    @action="messageAction"
    @openAttachment="downloadAttachment"
    label="Chat with Sam"
/>
```

| Prop or event | Contract |
| --- | --- |
| `messages` | Ordered oldest first. Each message has `id` (non-empty string, unique; a client-generated UUID works for unsent messages), `author` (string) and `sent-at` (ISO 8601 instant). It also has a `body` (text), at least one entry in `attachments`, or both. Optional: `author-name`, `status`, `read-by`, and `actions` (a list of keys from `actions`). |
| `attachments` | Per message, at most 10. Each has `id` (unique within the message), `kind` (`image` or `file`), and a source: a `MediaValue`, a local absolute path, or, for images only, an HTTPS URL. Optional: `name`, `mime`, `size` in bytes, `width` and `height` for images (to reserve space before the image loads), and `progress` (0 to 1) while sending. |
| `me` | The author value of the current user. Messages with this author are outgoing; all others are incoming. Required. |
| `status` | Outgoing only: `sending`, `sent`, `delivered`, `read` or `failed`. Absent on incoming messages. |
| `read-by` | Outgoing only, optional: display names of the people who have read this message. See [Read receipts](#read-receipts). |
| `typing` | Optional list of display names currently typing. Empty or absent hides the typing row. |
| `has-older` | Optional boolean. When true, the top of the transcript shows an activity row and `@loadOlder` may fire. Defaults to false. |
| `actions` | Optional ordered map of action key to label, or to `label` plus optional `destructive` and `icon` (with `-ios` / `-android` overrides). At most 4. Copy is always offered for messages with a body and needs no entry. |
| `@loadOlder` | Standard press callback. Fires once when the reader nears the oldest message while `has-older` is true; it doesn't fire again until the next publication. |
| `@read` | Receives the ID of the newest incoming message that has been fully on screen while the app is in the foreground. Fires only when that message is newer than the last one reported, at most once a second. |
| `@retry` | Receives the ID of a `failed` outgoing message the reader asked to send again. |
| `@action` | Receives the action key and the message ID, for an authored action chosen from a message's menu. |
| `@openAttachment` | Receives the message ID and attachment ID when the reader opens a file that has no local source. The app downloads it and republishes it with a local path, which then opens. |
| `count`, `window-from`, `window-to` | Optional windowed mode for long chats; see [Long chats](#long-chats). All three together, or none. |
| `@windowChange` | Windowed mode only. Receives `($from, $to)`, the absolute range of messages native wants published next, as on `native:virtual-list`. |
| `scroll-to` | Optional message ID to bring on screen, such as a search result or the message a reply quotes. Scrolls when it changes, never while it stays the same, as `auto-scroll-to` does on Mobile UI's lists. |
| `label` | Required accessible name for the transcript, such as "Chat with Sam". |
| `class` | External EDGE layout only. |

There is no `native:model`, selection or editing. PHP owns every message,
attachment and status. Chat only displays them and reports intent.

## Chat Composer: public API

```blade
<native:bottom-bar>
    <firstlight:chat-composer
        native:model.debounce.300ms="draft"
        :attachments="$pendingFiles"
        placeholder="Message"
        attach="photos,camera,files"
        @send="send"
        @attach="addAttachment"
        @removeAttachment="removeAttachment"
        @typing="whisperTyping"
        label="Message to Sam"
    />
</native:bottom-bar>
```

| Prop or event | Contract |
| --- | --- |
| `value` / `native:model` | The draft text, as on Text Area: focused text with the native editing buffer and the standard `live`, `blur` and `debounce` sync modes. |
| `attachments` | List of `MediaValue` waiting to be sent, shown as a removable tray above the text. At most 10. |
| `placeholder` | Optional hint text. |
| `max-lines` | Lines the input grows to before it scrolls. Defaults to 6. |
| `attach` | Which sources the attach button offers: any of `photos`, `camera` and `files`. Absent hides the attach button. |
| `@send` | Standard press. Enabled only when the text has non-whitespace content or there is at least one attachment, and not while `disabled`. Before the press, native code flushes the draft text, so PHP reads the final text whatever the sync mode. PHP clears the draft and the tray by publishing. |
| `@attach` | Receives the temporary absolute path of each picked file, in pick order, as Media's `@change` does. The screen commits it with `MediaStorage::commit()` and adds the `MediaValue` to `attachments`. Required when `attach` is set. |
| `@removeAttachment` | Receives the index of the tray item the person removed. |
| `@typing` | Optional press, at most once every 3 seconds while the person is editing. It drives Vibe whispers without sending every keystroke to PHP. |
| `disabled` | Strict boolean. Disables input, attach and send. |
| `label`, `a11y-hint` | `label` is the required accessible name of the input. |
| `class` | External EDGE layout only. |

Kept drafts work as on any field: a screen using `KeepsDrafts` keeps the
draft text. It doesn't keep the tray, which holds stored files.

## Presentation

- **Bubbles.** Outgoing messages align to the trailing edge in the theme's
  accent; incoming ones to the leading edge in a neutral surface. Consecutive
  messages from the same author within five minutes form a group: tighter
  spacing, one tail, and, in conversations with more than one other author,
  the `author-name` above the group's first incoming bubble.
- **Images.** Shown inside the bubble at their aspect ratio, bounded in size,
  with space reserved from `width` and `height`. Several images form a grid
  of up to four tiles, with a "+N" tile beyond that. Tapping one opens a
  full-screen viewer with pinch zoom, swiping between the message's images,
  and the platform share action.
- **Files.** A row with a document icon from the MIME type, the name, and
  the size. Tapping a file with a local source opens the platform preview;
  without one it fires `@openAttachment`.
- **Sending.** An attachment with `progress` shows a determinate progress
  ring over it.
- **Days.** A day separator precedes the first message of each calendar day,
  in the application locale and the phone's timezone, or the `timezone`
  attribute when set. A Laravel app's timezone is usually UTC, which would
  put every time off the phone's clock.
  Times show on demand (long press on iOS, tap on Android) and always to
  assistive technology.
- **Status.** Only the newest outgoing message shows its status: Sending,
  Sent, Delivered or Read. A `failed` message always shows "Not sent" with a
  retry affordance. Status labels are package chrome strings.
- **Typing.** A row after the newest message reads "Sam is typing", "Sam and
  Alex are typing", or "Several people are typing", with an animated ellipsis
  that Reduce Motion stops.
- **Long press.** The platform menu offers Copy (for a body), then the
  message's authored actions in order; destructive ones use the platform's
  destructive role. Destruction itself is confirmed in PHP, for example with
  Confirmation Dialog.

## Read receipts

Approved by wojt on 2026-11-28.

- **One-to-one.** Only the newest outgoing message shows a status. "Read"
  means the other person has read up to it.
- **Groups.** The newest outgoing message's status becomes "Read by Sam" or
  "Read by Sam and Alex". With three or more readers it reads "Read by Sam
  and 2 others"; tapping it, or its accessibility action, lists everyone.
  When everyone in the conversation has read it, it can simply say "Read".
- **The control never computes receipts.** The app sets `status` and
  `read-by` on the newest outgoing message from its server's read cursors
  ("read up to message N" per member). Older messages carry neither.

This keeps the transcript quiet, matches how iMessage, WhatsApp and Signal
show receipts on the latest message, and needs one cursor per member on the
server rather than a row per message.

## Scrolling

- **Opening** shows the newest message at the bottom, with no visible scroll.
- **New messages** at the end keep the transcript pinned when the reader is
  at the bottom. When the reader has scrolled up, the position holds and a
  "New messages" pill shows the count; tapping it scrolls to the bottom. A
  new outgoing message always scrolls to the bottom.
- **Older messages** published above the current ones keep the reader's
  position, anchored on the first visible message's ID. No jump, no flash.
- **Changes to an existing ID** (status, body, attachment progress) update
  that row in place. An image that finishes loading doesn't move the rows
  around it when `width` and `height` were given.
- **Keyboard.** Scrolling down dismisses the keyboard interactively. The
  transcript's bottom inset follows the bottom bar that hosts the composer.

## Long chats

Both renderers are lazy, so only rows near the screen exist natively,
whatever the length. The cost of a long chat is the publication: every
message PHP publishes travels in the tree. So Chat has two modes.

- **Plain mode (default).** `messages` is everything loaded so far, at most
  500. `@loadOlder` fetches more history from the server. This suits most
  chats and is the simplest to author.
- **Windowed mode.** For chats longer than the publication limit, Chat
  follows `native:virtual-list`'s contract:
  - `count` is the total number of messages the screen holds, of any length.
    Index 0 is the oldest and `count - 1` the newest.
  - `messages` is only the slice from `window-from` to `window-to`
    inclusive, at most 500.
  - Native fires `@windowChange($from, $to)` as the visible range moves, and
    the next publication sends that slice. It is registered with core's
    `virtual_window` callback kind, so core decodes the two integers.
  - A screen can use core's `HasVirtualListWindow` concern (`setVirtualWindow()`
    and its window state) unchanged.
  - Rows outside the window are placeholders at the height native last
    measured for that message ID, or an estimate, so nothing on screen moves
    when the slice changes. Placeholders are hidden from assistive
    technology.
  - Opening still shows the newest message, so the first window should end at
    `count - 1`.
  - `@loadOlder` still fetches history beyond index 0. When older messages
    arrive, every index grows, and the position holds because rows are
    anchored by message ID, not by index.
  - Grouping and day separators at the window's edges are recalculated when
    the neighbouring message arrives. The default window is large enough that
    the edges are off screen when that happens.

`scroll-to` works in both modes. In windowed mode the window has to contain
the message, so the screen moves the window and sets `scroll-to` in the same
publication, as `scrollVirtualListTo()` does.

Messages normally come from the on-device SQLite cache, so a windowed screen
pages through Eloquent rather than the network.

## State timing

- **Chat is display and action.** A publication replaces the message list.
  Rows are matched by `id`, so unchanged rows keep their identity and only
  changed rows redraw. Programmatic publications never emit events.
- **`@read` is deduplicated natively** against the last ID it reported, and
  reset when the published messages no longer contain that ID.
- **The composer is focused text,** like Text Area. Its tray is
  server-authoritative: a pick shows a pending tile until PHP publishes the
  committed `MediaValue`. A removal hides the tile until the next
  publication.
- **Optimistic sending is the screen's job.** It adds the message with
  `status: sending` and its client ID before the server answers, then
  republishes the same ID as `sent` or `failed`. Firstlight's `PendingChanges`
  can count what is waiting.

## Accessibility

- **Reading order** is oldest to newest, top to bottom, whatever the scroll
  anchor.
- **Each message reads as one element:** "You" or the author name, the body,
  attachments as "2 photos" or "File, Invoice.pdf, 240 KB", the time, and for
  outgoing messages its status. Images use their file name unless the app
  gives an `a11y-label` per attachment.
- **Every gesture has an accessibility action.** Copy, authored actions,
  Retry, Open attachment, Remove attachment and Send are all available
  without long press or swipes.
- **Announcements.** When the reader is at the bottom, an arriving incoming
  message is announced politely. The typing row is announced once, when it
  appears.
- **Text size.** Bubbles, the tray and the composer scale with text size and
  wrap rather than truncate.
- **Targets.** Every affordance, including the New messages pill, retry, tray
  remove buttons, attach and send, meets 44 pt / 48 dp.

## Platform expression

### iOS

iOS 18.2 is the minimum, per `Package.swift`.

- **Transcript.** A SwiftUI `ScrollView` with a `LazyVStack` keyed by message
  ID.
  - `defaultScrollAnchor(.bottom)` opens it at the newest message.
  - `scrollPosition(id:)` keeps the anchor message in place when older
    messages are inserted.
  - `onScrollVisibilityChange` drives `@read`; a top sentinel drives
    `@loadOlder`.
  - `contextMenu` with a preview provides the long-press menu.
  - `.scrollDismissesKeyboard(.interactively)` dismisses the keyboard.
- **Attachments.** Images load with `AsyncImage` for URLs, and from file for
  local paths. The full-screen viewer is a `fullScreenCover` with a paged
  `TabView` and a zoomable image. Files open in QuickLook.
- **Composer.** A vertical-axis `TextField` with `lineLimit(1...max)`. The
  attach `Menu` offers PhotosPicker, camera and `fileImporter`, as Media does.
  The send button uses the SF Symbol `arrow.up.circle.fill`.

### Android

- **Transcript.** A Material 3 `LazyColumn` with `reverseLayout = true` over
  the messages newest first, keyed by message ID. The newest message sits at
  the bottom, and older pages extend upward without moving the visible rows.
  - `LazyListState` reports visible items for `@read`, and the far end for
    `@loadOlder`.
  - Long press opens a `DropdownMenu` anchored on the bubble, with a haptic.
  - TalkBack traversal must be checked top to bottom with the reversed
    layout. If it's wrong, semantics `traversalIndex` fixes it.
- **Attachments.** Images load with Coil's `AsyncImage`, which List Item
  already uses, for both URLs and local files. The full-screen viewer is a
  dialog with a `HorizontalPager` and pinch zoom. Files open with
  `ACTION_VIEW` through the host FileProvider.
- **Composer.** An `OutlinedTextField` with `maxLines`. The attach button
  opens Media's source chooser: `PickVisualMedia` (multiple), `TakePicture`
  and `OpenDocument`. The send button is a Material filled icon button.

Neither platform uses a WebView or Mobile UI's list.

## How events carry IDs

NativePHP passes the text of a TEXT_CHANGE event to its callback as the first
argument after any arguments written in the expression. So native code sends
IDs as the event text, with no core change:

- `@read` and `@retry` are registered as written; the handler receives `$id`.
- `@action` is registered once per authored action key, with the key appended
  through `CallbackExpression::appendValue`, so `messageAction` receives
  `($key, $id)`.
- `@openAttachment` is registered once per file attachment without a local
  source, with the message ID appended, and receives the attachment ID as
  the text: `($messageId, $attachmentId)`.
- `@attach` carries the temporary path of the pick as the text, as Media's
  `@change` does; the screen commits it.
- `@removeAttachment` is registered once per tray item with its index
  appended.
- `@loadOlder`, `@send` and `@typing` are plain presses.

## Failure behaviour

Chat fails before publication for:

- a missing `me` or `label`;
- messages that aren't a list, or more than 500 in one publication;
- a message without `id`, `author` or a parsable `sent-at`, or with neither a
  body nor attachments;
- duplicate message IDs, or messages out of `sent-at` order;
- `status` or `read-by` on an incoming message, or an unknown status;
- more than 10 attachments, an unknown `kind`, a missing or invalid source, a
  remote URL on a file, duplicate attachment IDs, or `progress` outside 0 to
  1;
- more than 4 actions, a blank action label, or a message `actions` entry
  naming an unknown key;
- in windowed mode: only some of `count`, `window-from` and `window-to`; a
  window outside `0 .. count - 1` or with `window-from` after `window-to`; a
  `messages` length that differs from the window's size; or
  `@windowChange` without the window;
- a `scroll-to` that isn't a published message ID.

Chat Composer fails before publication for:

- a missing `label`;
- unknown `attach` sources, or `attach` without `@attach`;
- `disk` or `directory`, since the screen commits picks itself;
- `attachments` that aren't `MediaValue`, or more than 10 of them;
- a `max-lines` below 1;
- a non-boolean `disabled`.

## Not in this control

| Piece | Where |
| --- | --- |
| Real-time connection, typing whispers, presence | Vibe, from the screen. A later PHP concern on `NativeComponent` can throttle whispers, expire typing names, and call the read handler. |
| Push, badges, tapped notifications | The app's push plugin, using core's general notification APIs (mobile-air #780, #781, #782). |
| Uploading and downloading attachments | The app, with its own storage and server. |
| Unread counts, read cursors, sequence numbers | The app's server. |
| A ready-made chat stack (sync, outbox, push presentation, reply from notification) | An optional chat plugin that consumes these controls. Apps can build their own instead. |

## Remaining decisions

None. 500 messages per publication, also the largest window, is approved as
the limit; measure it on a device during development, and lower it if
publication stutters.
