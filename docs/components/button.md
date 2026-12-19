---
title: Button
description: Public API, variants, states, accessibility, adapter behaviour, compatibility, and visual evidence for Firstlight Button.
type: reference
audience: consumer
sources:
  - src/Elements/Concerns/AcceptsConfirmationHaptic.php
  - nativephp.json
  - src/Components/Button.php
  - src/Elements/Button.php
  - src/Elements/Concerns/AcceptsHaptic.php
  - tests/Feature/ButtonElementTest.php
  - vendor/nativephp/mobile-ui/src/Components/Button.php
  - vendor/nativephp/mobile-ui/src/Elements/Button.php
  - resources/ios/ButtonRenderer.swift
  - resources/ios/ButtonControl.swift
  - resources/android/ButtonRenderer.kt
  - vendor/nativephp/mobile-ui/resources/ios/NativeUIButtonRenderer.swift
  - vendor/nativephp/mobile-ui/resources/android/ButtonRenderer.kt
---

# Button

Button performs one immediate, labelled action. Firstlight includes it because a coherent UI library is expected to provide its foundational action control under the same `<firstlight:...>` namespace and semantic conventions as the rest of the catalogue.

The current component deliberately wraps the adequate `nativephp/mobile-ui` Button. It keeps a stable Firstlight API while reusing the official SwiftUI and Material 3 renderers instead of maintaining duplicate native code.

## Complete example

```blade
<firstlight:button
    variant="primary"
    size="md"
    icon="check"
    :loading="$saving"
    :disabled="! $canSave"
    a11y-hint="Saves the current form"
    @press="save"
>
    Save changes
</firstlight:button>
```

The same authored tag works on iOS and Android. A self-closing form with a `label` prop is also accepted, but the text slot is preferred for ordinary Blade markup.

## Props

| API | Accepted type | Purpose |
| --- | --- | --- |
| Text slot / `label` | non-empty `string` | Visible button text. Required. |
| `confirmation-haptic` | `inherit` (default), `on`, `off` | Controls the success haptic after the action, including a successful `submit()` without a message. See [Play haptics](../how-to/play-haptics.md). |
| `variant` | `primary`, `secondary`, `destructive`, `success`, or `ghost` | Semantic action intent. Defaults to `primary`. |
| `size` | `sm`, `md`, or `lg` | Native control size. Defaults to `md`. |
| `disabled` | `bool` | Prevents interaction and exposes native disabled state. Defaults to `false`. |
| `loading` | `bool` | Shows native progress presentation and prevents interaction. Defaults to `false`. |
| `icon` | `string` | Optional leading cross-platform icon name. Accepts a [custom icon](../how-to/use-custom-icons.md) as `custom:<name>`. |
| `icon-ios`, `icon-android` | `IosSymbol`, `AndroidSymbol`, or `string` | Optional per-platform override for the leading icon. |
| `icon-trailing` | `string` | Optional trailing cross-platform icon name. |
| `icon-trailing-ios`, `icon-trailing-android` | `IosSymbol`, `AndroidSymbol`, or `string` | Optional per-platform override for the trailing icon. |
| `glass` | `regular` or `prominent` | On iOS 26 and later, draws the button in Liquid Glass: `regular` is clear glass with a system label colour that stays legible over light or dark content, and `prominent` is glass filled with the variant's colour. For actions that float over content, such as over a photo or map. Earlier iOS and Android keep the variant's usual look. |
| `haptic` | a `FirstlightUI\Haptics\Haptic` case or its name, such as `keypress` | Haptic the device plays as the tap lands, before PHP runs. Silent by default; `none` is accepted. See [Play haptics](../how-to/play-haptics.md). |
| `a11y-label` | `string` | Replaces the visible text as the accessible name. |
| `a11y-hint` | `string` | Adds supplementary VoiceOver or TalkBack context. |
| `class` | `string` | External EDGE layout utilities. |

Button always has visible text. Use Icon Button for an icon-only action.

## Events and values

`@press` invokes the named PHP action once for a native user press. Button has no bound value, options, `native:model`, or `@change` event.

## State timing

A press emits immediately. The native button keeps only transient platform press feedback; PHP owns the action result and publishes any subsequent `loading`, `disabled`, label, or layout state. Programmatic publications do not emit a press.

Button stays silent on tap unless it sets `haptic`. This plays on touch down on Android and as the tap fires on iOS, before PHP runs. Use `keypress` on a PIN keypad. Use `confirmation-haptic="on"` for a successful save instead.

## Disabled, loading, and failure behaviour

Disabled and loading buttons do not emit. Loading replaces the ordinary content with native progress presentation while retaining the action's accessible context.

A missing, `null`, empty, or whitespace-only label throws an `InvalidArgumentException`. `disabled` and `loading` require real booleans. Unsupported variants or sizes also throw. Attached menus, custom typography, the Mobile UI `glass` class (use the `glass` prop), unknown `glass` styles, navigation directives, field props or bindings, long press, double tap, press-down, and press-up callbacks are outside this component's contract and fail rather than silently widening the API.

## Accessibility

The visible text is the accessible name by default. `a11y-label` replaces it, and `a11y-hint` adds context. The native renderers expose the button role, disabled state, press interaction, Dynamic Type or system font scaling, platform focus behaviour, and platform target sizing. Android also announces loading as a state description.

## Platform behaviour

iOS uses the official Mobile UI SwiftUI `Button` renderer for `primary`, `destructive`, `success` and glass buttons, with native button styles, control sizes, progress presentation, icon layout, VoiceOver metadata, and semantic theme tokens. On iOS, `ghost` uses a Firstlight renderer: the same plain, tinted SwiftUI `Button`, with at least a 44-point touch target. Mobile UI's plain ghost button only responds to taps on its text. `secondary` without glass also uses a Firstlight renderer: SwiftUI's `.bordered` style, a light tint of the secondary colour with the label in that colour. Apple uses this lower emphasis for secondary actions, where Mobile UI draws a second filled button. On Android, `secondary` is Material 3's `FilledTonalButton`, the same emphasis. Android uses the official Mobile UI Material 3 `Button`, `FilledTonalButton`, or `TextButton` renderer, wrapped by Firstlight so TalkBack reaches one named Button node, with native state layers, progress presentation, icon layout, TalkBack metadata, and semantic theme tokens.

On iOS 26 and later, buttons in a Bottom Sheet footer take Liquid Glass without `glass`: `secondary` and `ghost` as regular glass, the others as prominent glass. Elsewhere a button is only glass when it sets `glass`, because Apple keeps Liquid Glass for controls that float over content.

The shared variants express the same intent without forcing pixel parity. `destructive` is currently a semantic visual variant; Firstlight does not expose an Apple-only action-role prop.

## Why an adapter?

The official Mobile UI primitive already satisfies this contract. Firstlight therefore wraps it for catalogue and namespace consistency instead of rebuilding it. The public type remains `firstlight.button`, so Firstlight can move to package-owned renderers later without changing consumer markup if a durable cross-platform requirement genuinely outgrows Mobile UI. Generally useful renderer improvements should be contributed upstream where practical.

## Compatibility

Button supports the versions listed in the current [compatibility reference](../reference/compatibility.md). The host application must compile the installed `nativephp/mobile-ui` iOS and Android renderers that the Firstlight adapter declares.

## Screenshots

| Platform | Light | Dark |
| --- | --- | --- |
| iOS | ![Button on iOS in light mode](../screenshots/button/ios-light.png) | ![Button on iOS in dark mode](../screenshots/button/ios-dark.png) |
| Android | ![Button on Android in light mode](../screenshots/button/android-light.png) | ![Button on Android in dark mode](../screenshots/button/android-dark.png) |
