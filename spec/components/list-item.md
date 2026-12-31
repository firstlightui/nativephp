---
title: List Item component contract
description: Public row content, action, icon, accessibility, failure, and paired-renderer contract for Firstlight List Item.
status: current
audience: maintainer
sources:
  - Constitution.md
  - spec/reference/icons.md
  - nativephp.json
  - vendor/nativephp/mobile-ui/src/Elements/ListItem.php
  - vendor/nativephp/mobile-ui/resources/ios/NativeUIListItemRenderer.swift
  - vendor/nativephp/mobile-ui/resources/android/ListItemRenderer.kt
---

# List Item Component Contract

## Purpose and state class

`<firstlight:list-item>` is one tappable application row with a headline,
optional supporting text, optional leading identity, and optional trailing
affordance. It is an action/display component: PHP owns the action outcome and
published metadata while native code owns transient press feedback and swipe
reveal state.

List Item is not a generic row layout, collection container, selectable row,
navigation destination, or host for arbitrary controls. `navigates` is a
presentation hint for a row whose `@press` opens a screen; PHP still performs the
navigation. List and List Section
arrange List Items; swipe-enabled rows require a List host.

## Public API

`confirmation-haptic` controls [success feedback](../reference/haptics.md)
for the row. Swipe and context menu descriptors can override it per callback.

```blade
<firstlight:list-item
    headline="Account"
    supporting="Manage your profile and security"
    leading-icon="person"
    leading-icon-ios="person.crop.circle"
    leading-icon-android="account_circle"
    navigates
    a11y-hint="Opens account settings"
    :disabled="! $canManageAccount"
    @press="openAccount"
/>
```

| Prop or event | Contract |
| --- | --- |
| `headline` | Required non-empty primary text and default accessible name. |
| `supporting` | Optional nullable secondary text; null/empty/whitespace omit it. |
| `leading-icon` | Optional non-empty shared icon name. Mutually exclusive with other leading content. |
| `leading-icon-ios` | Optional `IosSymbol|string` override; requires `leading-icon`. |
| `leading-icon-android` | Optional `AndroidSymbol|string` override; requires `leading-icon`; typed variants are preserved. |
| `leading-icon-tone`, `trailing-icon-tone` | Optional `neutral`, `info`, `success`, `warning`, or `danger`; uses active theme semantic colours. |
| `leading-icon-color`, `trailing-icon-color` | Optional `#RGB`, `#RRGGBB`, or `#AARRGGBB`; explicit colour wins over tone on both platforms. |
| `leading-avatar` | Optional non-empty image source representing the row subject. Mutually exclusive with other leading content. |
| `leading-monogram` | Optional one- or two-grapheme identity marker. Mutually exclusive with other leading content. |
| `leading-label` | Nonblank text identity without the monogram length limit; mutually exclusive with other leading content. |
| `trailing-icon` | Optional non-empty shared decorative affordance icon. Mutually exclusive with `trailing-text`. |
| `trailing-icon-ios` | Optional `IosSymbol|string` override; requires `trailing-icon`. |
| `trailing-icon-android` | Optional `AndroidSymbol|string` override; requires `trailing-icon`; typed variants are preserved. |
| `trailing-text` | Optional nullable metadata. Non-empty text is mutually exclusive with `trailing-icon`; null/empty/whitespace omit it. |
| `trailing-status` | Nonblank Status Label content, mutually exclusive with trailing icon/text. |
| `trailing-status-tone` | Existing neutral/info/success/warning/danger semantic tone, defaults neutral; requires a status. |
| `navigates` | Optional boolean, default false, `navigates()` fluent setter. Marks a row that opens another screen. iOS draws the system disclosure indicator (`chevron.forward`, footnote semibold, tertiary label colour, hidden from VoiceOver) after any trailing text or status, as UIKit navigation rows do. Android draws nothing: Material 3 list items show no disclosure indicator, and Article V.4 forbids imitating it. Combining it with `trailing-icon` fails. Publishes `navigates: true` only when set. |
| `state` | normal (default), provisional (secondary foreground), or pending-removal (struck-through headline/supporting); actions remain enabled unless separately disabled. |
| `state-label` | Required nonblank authored spoken meaning for nonnormal state; platform state/value semantics, independent of accessible-name override. |
| `leading-actions`, `trailing-actions` | Optional arrays of labelled callback descriptors; see Swipe actions below. |
| `swipe-hint` | Optional boolean (`swipeHint` alias, `swipeHint(bool $value = true)` setter). Publish `swipe_hint: true` only when enabled. |
| `context-menu` | Optional array of labelled callback descriptors with `disabled`; see Context menu below. |
| `disabled` | Prevents row and swipe action presses and exposes native disabled semantics. Defaults to `false`. |
| `a11y-label` | Optional replacement for the row's combined visible accessible name. |
| `a11y-hint` | Optional supplementary screen-reader context. |
| `@press` | Required standard NativePHP action callback. |
| `class` | External EDGE layout only. |

Blade documentation uses kebab-case. PHP attribute adaptation also accepts the
matching camelCase aliases. The fluent icon methods retain NativePHP's shared
argument order and types:

```php
->leadingIcon(
    ?string $name = null,
    IosSymbol|string|null $ios = null,
    AndroidSymbol|string|null $android = null,
)
->trailingIcon(
    ?string $name = null,
    IosSymbol|string|null $ios = null,
    AndroidSymbol|string|null $android = null,
)
```

## Empty, action, and failure behaviour

Supporting text and both content edges may be absent. The component then
publishes one ordinary headline-only row. `supporting` and `trailing-text` accept
null and empty strings (literal or bound), omitting the slot. Fluent setters can
clear prior text; clearing text does not erase an existing trailing icon.
Other optional content retains its existing non-empty validation.

Icon tones map neutral to `on-surface-variant`, info to `primary`, success to
`success`, warning to `warning`, and danger to `destructive`. Warning colour
props are resolved through the shared WarningColors helper before publication,
including both palettes and amber fallbacks. Without a tone, leading icons
retain primary and trailing icons on-surface-variant. Explicit icon colour
overrides tone. These props have camelCase aliases and fluent setters and do
not tint avatars, monograms, trailing text, or swipe actions.

A user press emits once. Programmatic publication never emits. A disabled row
does not emit and remains visibly and accessibly disabled. The row has no
model, selected value, loading state, change event, or optimistic application
state.

Missing or blank `headline`, a missing press callback, non-string text, a
non-boolean `disabled`, invalid icon override types, icon overrides without a
shared fallback, multiple leading sources, multiple trailing affordances, and
unsupported APIs fail with actionable `InvalidArgumentException` messages.
Unsupported APIs include overline text, embedded controls, secondary embedded
actions, `trailing-menu`, raw `@longPress`, navigation directives, selection, field state,
non-icon arbitrary colours, elevation, typography, and child content.

## Swipe actions

List Item accepts `leading-actions` / `trailing-actions`, camelCase aliases, and
fluent `leadingActions(array)` / `trailingActions(array)`. Each action requires
non-empty string `method` and `label`. Optional keys are `icon`, `ios`, `android`, nullable boolean `confirmationHaptic`, boolean `fullSwipe`,
and `role` (empty or `destructive`). Platform icon overrides require a shared
fallback and use the official IconResolver; Android variant metadata survives
publication. Unknown keys and malformed descriptors fail before publication.

Firstlight registers callback expressions through the standard EDGE registry
and emits private `firstlight_leading_actions_json` /
`firstlight_trailing_actions_json` string props containing `cb`, `label`, `icon`,
`icon_variant`, `role` and, only when opted in, `full_swipe: true`. It never emits upstream `leading_actions_json`,
`trailing_actions_json`, or `on_swipe_delete`: swipe ownership must not be
duplicated by the delegated List renderer.

Swipe rows belong inside List, including sections. The first action is nearest
its logical edge on both platforms, including RTL. Actions default to reveal-and-tap.
Only the first action on each edge can set `fullSwipe` to true. On iOS, the
opted-in button expands horizontally beyond the resting drawer width. Release
at or beyond 75% of the row width dispatches its normal callback once. Cancel,
retract below threshold or omit the opt-in to prevent full-swipe dispatch.
Android remains reveal-and-tap. Primary row press stays independent.
The published action callback must still belong to the enabled row before
dispatch. Programmatic changes never emit actions. Disabled rows expose no
swipe buttons or screen-reader actions. Both platforms reset reveal state
on row configuration changes and use
a foreground tap to close an open drawer.

On appearance, an enabled row flagged with `swipe-hint` previews the first
action at each available edge, trailing then leading, and settles closed.
Skip reduced motion. Wait 400 ms, then reveal up to 64 pt/dp or one quarter
of the row width, whichever is smaller (220 ms out, 160 ms hold, 220 ms back
per edge). Touch cancels immediately without consuming the gesture. This is
visual only: no open drawer, extra accessibility actions, callbacks or stored
history. Republishing the same visible row does not replay the hint. The app
selects the row and whether to flag it on subsequent appearances.

PHP owns deletion. Destructive intent selects native semantic theme colours,
not SwiftUI's optimistic destructive-button role or a native dismissal state.
The existing destructive-list helper remains responsible for confirmation,
authorization, persistence, and row removal. Per-action tint/disabled options
and the legacy swipe-delete shortcut remain excluded.

## Context menu

Decision: the context menu is a List Item feature, not a wrapper tag. A
wrapper around arbitrary content would need a child slot (out of catalogue as
layout), would conflict with List Item's single accessibility node, and could
not attach to the iOS List row that owns the swipe gesture. The row already owns
its long press, so the menu attaches to it.

List Item accepts `context-menu`, the `contextMenu` alias, and fluent
`contextMenu(array)`. Each item requires non-empty string `method` and `label`.
Optional keys are `icon`, `ios`, `android`, nullable boolean `confirmationHaptic`, `role` (empty or `destructive`), and
`disabled` (bool). Icon overrides require a shared fallback and resolve through
IconResolver. Unknown keys (including nested `items`) and malformed values fail
before publication. An empty array publishes nothing.

Firstlight emits a private `firstlight_context_menu_json` string prop with
`cb`, `label`, `icon`, `icon_variant`, `role`, and `disabled`. Disabled items
publish `cb: 0` and register no callback. It never emits upstream
`trailing_menu` or `on_long_press`.

A long press on an enabled row presents the menu; the row `@press` never fires
from a long press. Choosing an enabled item dispatches its callback once
through the standard press event after re-checking that the callback belongs to
an enabled item of the currently published, enabled row. Disabled rows have no
menu, long-press action, or menu accessibility actions. Republishing closes an
open Android menu; a retained iOS system menu dispatches nothing.

Destructive role selects native destructive styling only; PHP owns
confirmation and removal. Submenus, sections, selection/checkmark state,
shortcuts, custom previews, and per-item colours are excluded.

Accessibility: every enabled item is a VoiceOver accessibility action and a
TalkBack custom action named by its label, available without a long press.
Android also exposes the row's semantic long-click to open the visible menu.
Menus follow layout direction, including RTL.

Platform expression: SwiftUI `.contextMenu` with `Button(role:)` and `Label`
items plus `.accessibilityActions`; Material 3 `DropdownMenu` /
`DropdownMenuItem` with `MenuDefaults.itemColors` for destructive items,
opened from `combinedClickable(onLongClick:)` and anchored at the press point.

## Accessibility

The headline and supporting text form the default accessible row name.
Leading label and trailing status are also included when present. Status
uses the existing contrast-aware native Status Label composition and is not
a nested target. At accessibility text sizes it moves beneath row text to
avoid squeezing the headline. Provisional state retains readable contrast;
pending-removal never removes the row or starts sync on the native side.
`a11y-label` replaces that combined name and `a11y-hint` adds context. The row
is one native button node. Disabled state is exposed through native semantics.
Its interaction target is at least 44 points on iOS and 48 dp on Android.

Leading avatar, monogram, and icons and the trailing icon are decorative inside
that node. They remain silent to VoiceOver and TalkBack. List Item has no
independent icon-only action; consumers use a separate Icon Button rather than
nesting a second target inside the row.

## Platform expression

- iOS composes a SwiftUI `Button` row with Apple-native headline/supporting
  typography, optional avatar, monogram, or symbol, optional trailing metadata
  or symbol, native pressed and disabled behaviour, and a 44-point minimum.
- Android uses Material 3 `ListItem` inside one enabled-aware clickable surface,
  with native headline/supporting typography, content slots, ripple and disabled
  semantics, and a 48-dp minimum. When the row's direct parent node is `list`,
  `list_section` or `firstlight.list` it paints `surface`, covering Mobile UI's
  grouped-section `surfaceVariant` card; elsewhere its container is transparent,
  as on iOS, because Compose layouts do not clip children to a parent's rounded
  corners. A row with swipe
  actions paints `surface` while it is dragged open, to cover the actions.

Swipe presentation belongs to the paired List Item controls: SwiftUI
buttons with a common 44-point height and corner radius, a horizontal UIKit
pan recognizer and named VoiceOver actions, and a Compose reveal with Material surfaces,
theme foreground/background pairs, and TalkBack custom actions. The upstream
List adapter continues to own collection chrome, refresh, and pagination.

Shared hierarchy and action meaning are identical while geometry, typography,
pressed state, and spacing remain native to each platform.

## Primitive audit and paired-renderer decision

Mobile UI 0.3.0 provides a broad `list_item` primitive with genuine SwiftUI
and Material 3 row composition. Its Android renderer correctly disables the
row click target. Its iOS renderer only reduces opacity when `disabled`; the
shared `applyClickHandlers` modifier still dispatches the row callback and does
not expose disabled accessibility state. The primitive also exposes embedded
selection controls, independent trailing actions, menus, swipes, colours, and
elevation outside this contract.

An adapter therefore cannot meet the required disabled action and accessibility
semantics equally. Firstlight uses paired renderers through the official
SuperNative manifest seam while retaining the upstream component's adequate
native row composition. No WebView, parallel bridge, or general layout escape
API is introduced.

## Evidence boundary

Development evidence requires the strict Pest contract, manifest registration,
iOS behavior/accessibility/snapshot tests, Android behavior/semantics/Paparazzi
tests, full package gates, the exact-revision sibling showcase fixture, public
documentation, screenshot manifest registration, and constitutional review.

Simulator, emulator, screenshot, VoiceOver, TalkBack, and dated physical-device
evidence require explicit target permission. Missing runtime evidence remains
a release blocker and is never inferred from snapshots or source inspection.
