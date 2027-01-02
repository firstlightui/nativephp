# Changelog

All notable changes to this project will be documented in this file.

## 1.4.0-beta14 - 2027-01-02

Run `php artisan native:install --force` and rebuild both native apps after updating.

### Changed

- On iOS and Android, tapping the corner indicator opens a horizontally centred feedback card. The indicator stays in place on the card’s top trailing corner.

## 1.4.0-beta13 - 2027-01-02

Run `php artisan native:install --force` and rebuild the iOS app after updating.

### Fixed

- On iOS, corner feedback rechecks the active navigation bar when a notice appears or a full-screen viewer closes. The indicator sits over content below the bar, leaving toolbar actions accessible.

## 1.4.0-beta12 - 2027-01-02

Run `php artisan native:install --force` and rebuild the iOS app after updating.

### Fixed

- On iOS, corner feedback now stays below the selected tab’s navigation bar and clears the status bar when the tab has no navigation bar.

## 1.4.0-beta11 - 2027-01-02

Run `php artisan native:install --force` and rebuild both native apps after updating.

### Added

- Set `firstlight.feedback.position` to `corner` for [Transient Feedback](https://firstlightui.dev/docs/components/transient-feedback) below the trailing edge of the navigation bar. Tap the tick or exclamation mark to read the message or use its action. Held notices still appear in full at the top.

## 1.4.0-beta9 - 2026-12-31

Run `php artisan native:install --force` and rebuild the iOS app after updating.

### Fixed

- Dragging exposed List Item buttons on iOS no longer navigates back or runs the first action. Start a full swipe from a closed row, or tap a revealed button. Swipe from the screen edge to go back.

## 1.4.0-beta8 - 2026-12-31

Run `php artisan native:install --force` and rebuild the iOS app after updating.

### Added

- Set `'fullSwipe' => true` on the first [List Item](https://firstlightui.dev/docs/components/list-item#swipe-actions) action on either edge to let it stretch and run once on release at 75% of the row width on iOS. Existing callbacks and confirmation flows still apply. Unmarked actions and Android keep reveal-and-tap.

### Fixed

- iOS List Item swipe buttons now share the same rounded shape and 44-point height on short and tall rows.

## 1.4.0-beta7 - 2026-12-31

Run `php artisan native:install --force` and rebuild both native apps after updating.

### Added

- Set `decimals="1" suffix="°"` on a [Stepper](https://firstlightui.dev/docs/components/stepper) to show `22.0°` then `22.5°` in English on iOS and Android. Fixed decimals follow the device locale. Both options affect only the display and accessible value, leaving numeric callbacks unchanged.

### Fixed

- [Switch](https://firstlightui.dev/docs/components/switch) on iOS now requests selection feedback once when it sends a user change to PHP. Programmatic updates stay silent. `haptic="none"` and app and device settings still apply.

## 1.4.0-beta6 - 2026-12-30

### Added

- Set `swipe-hint` on a [List Item](https://firstlightui.dev/docs/components/list-item) to preview its swipe actions once on appearance. Touch cancels the hint and reduced motion skips it. Run `php artisan native:install --force` and rebuild both native apps.

## 1.4.0-beta5 - 2026-12-30

### Added

- Set `firstlight.feedback.position` to `top` to show all [Transient Feedback](https://firstlightui.dev/docs/components/transient-feedback) below the status bar and any top navigation on iOS and Android. The default remains `bottom`. Existing feedback calls stay the same. Run `php artisan native:install --force` and rebuild both native apps. A PHP-only update cannot add this option to older builds.

## 1.4.0-beta4 - 2026-12-22

### Changed

- Firstlight now supports NativePHP Mobile UI 0.12 alongside 0.11. The minimums remain Mobile 4.9 and Mobile UI 0.11. If you upgrade, run `php artisan native:install --force` and rebuild both native apps.

## 1.4.0-beta3 - 2026-12-19

### Added

- Use `confirmation-haptic="on"` to confirm a successful submit or deletion without a message. Use `off` to silence success feedback or `inherit` to follow `firstlight.haptics.confirmation`. List and toolbar actions can override their control with `confirmationHaptic`. Existing touch haptics and defaults are unchanged.
- `Haptics::isEnabled()` reads the user's app-wide choice on iOS and Android. Rebuild the native app to use the getter. See [Play haptics](https://firstlightui.dev/docs/how-to/play-haptics).

## 1.4.0-beta2 - 2026-12-15

### Fixed

- On iOS a Select chip stays inside a Chip Bar or other horizontal scroll view. On iOS 27 its label drew past the row's edge, over the padding beside it.
- On iOS a drag that starts on a Select chip scrolls the row it is in, and a tap opens the options. The menu opened as soon as a finger touched the chip, so a Chip Bar could not be scrolled from a Select chip. The chip opens the same system menu, and VoiceOver reads and activates it as before.

## 1.4.0-beta1 - 2026-12-15

### Added

- Chip Bar: `<firstlight:chip-bar a11y-label="…" :peek="$token">` puts Select and Date Picker chips in one row that scrolls sideways. With a new `peek` token, the row slides up to 48 points toward the hidden chips and back once, about 0.6 seconds after it appears. It does not move under Reduce Motion (iOS), Remove animations (Android), VoiceOver, Switch Control or TalkBack, and a touch stops it without sliding back. Children always present as chips. Apps need a new native build to use it.

### Known issues

- Chip Bar on iOS 27: a Select chip draws past the bar's edge, over the surrounding padding, because iOS draws its system menu button outside the bar's clipping. Date Picker chips and every Android chip are cut off at the bar's edge.

## 1.3.0 - 2026-12-12

First stable 1.3 release. It includes every change from 1.3.0-beta1 to 1.3.0-beta9 below, plus these documentation changes.

### Added

- Recipes for the new lock screen plugins, each 1.0: [Add Live Activities](https://firstlightui.dev/docs/how-to/add-live-activities) (`firstlightui/live-activities`), [Add Control Center controls and Quick Settings tiles](https://firstlightui.dev/docs/how-to/add-quick-controls) (`firstlightui/quick-controls`) and [Add home and lock screen widgets](https://firstlightui.dev/docs/how-to/add-widgets) (`firstlightui/widgets`). The starter plugin index lists all three, and Chat, as available.

### Changed

- [Add chat to your app](https://firstlightui.dev/docs/how-to/add-chat) installs Chat 1.0 and is no longer marked coming soon.

## 1.3.0-beta9 - 2026-12-08

### Fixed

- On iOS a Reorder List row dropped just below the last row of a section, such as a fourth tab into a tab bar holding three, now lands there. The drop was refused and the row went back. The list is now a `UITableView`, one table section per Reorder List section; SwiftUI's `List` can't move rows between sections, and the unmovable header rows it needed refused every drop at their own place.
- On iOS a Reorder List no longer shows the wrong items for a second or two after a drop. Rows were drawn by their place in the last published order, so when PHP published the new order they briefly showed other items. Rows are now drawn by value, and an order PHP corrects slides into place once the drop has settled.

## 1.3.0-beta8 - 2026-12-07

### Fixed

- On Android a List Item directly inside a `native:list` section paints the theme's surface again, as in 1.3.0-beta6. Since 1.3.0-beta7 those rows showed Mobile UI's grey grouped-section card instead. Rounded cards built from columns keep their rounded corners.
- On Android the Transient Feedback action, such as Undo, uses the opposite appearance's primary colour on the snackbar, or the snackbar's text colour when that is under 4.5:1. It used the theme's primary, which was low contrast on the dark snackbar.

## 1.3.0-beta7 - 2026-12-07

### Fixed

- On Android a Checkbox's helper text lines up with its label. It started 16dp further in.
- On Android a List Item outside a List paints no background of its own, as on iOS, so a rounded card holding List Items keeps its rounded corners. Inside a List rows keep the theme's surface colour.
- On Android, Transient Feedback is a Material snackbar on the inverse surface with its action beside the message, such as "BUPA received   Undo ✕" on one line. Success and danger feedback were filled tone-coloured blocks with the action on a second line on every phone. The icon keeps the tone's colour; warning keeps its warning colours.
- Status Label, List Item status, Badge, Callout and warning feedback keep the theme's text colour on every tone. When a tone's colour and its on-colour are under 4.5:1, Firstlight now deepens the colour instead of switching that one tone's text to black, which mixed black and white text across tones.

## 1.3.0-beta6 - 2026-12-06

### Added

- Chat's `ticks` attribute draws a WhatsApp-style tick beside every outgoing message from its `status`: one grey tick for `sent`, two grey for `delivered`, two in the theme's primary colour for `read`. VoiceOver and TalkBack read the status with each message. The newest message keeps its status line and `read-by`. Off by default. See [Chat](https://firstlightui.dev/docs/components/chat#read-receipts).

### Fixed

- On Android, long-pressing an image or file in a Chat message opens the message menu instead of opening the attachment, so a message with only files has Delete and other actions again. A tap still opens it.

## 1.3.0-beta5 - 2026-12-06

### Added

- List's `content-inset-bottom` keeps space after the last row, inside the scroll view, so rows still scroll under a floating action and the end of the list stops above it. See [List](https://firstlightui.dev/docs/components/list#floating-actions).

### Fixed

- On Android a List no longer ends under the screen's Toolbar. A list too short to scroll left its last row under the toolbar, which only hides as a list scrolls.
- On Android a Toolbar on a screen pushed inside a tab sits 16dp above the bottom, not 96dp. mobile-air hides the tab bar on pushed screens, so the toolbar floated over empty space where it had been.

## 1.3.0-beta4 - 2026-12-04

### Fixed

- TalkBack reaches Reorder List's section headings. The list's `a11y-label` made TalkBack focus the whole list as one item and skip them.
- Reorder List announces a row's place after PHP publishes the move, so a move PHP corrects or refuses is no longer announced as if it had happened.
- Reorder List no longer offers Move up or Move down past a locked row on Android, or adds its own copies of VoiceOver's edit-mode Move up and Move down on iOS.
- TalkBack reads a tab's badge in the `firstlight:tabs` bar, such as "Inbox, 3".

## 1.3.0-beta3 - 2026-11-29

### Changed

- The starter plugin index lists App Shortcuts 1.0 as available, and [Add Siri and app icon shortcuts](https://firstlightui.dev/docs/how-to/add-app-shortcuts) installs `firstlightui/app-shortcuts:^1.0` instead of the alpha.

## 1.3.0-beta2 - 2026-11-28

### Fixed

- Chat Composer keeps the keyboard after Send on iOS, so the next message can be typed straight away.
- Chat opens with its newest message in view on iOS, instead of a few messages short once photos or long messages make the transcript taller than the screen.
- Chat keeps following after you send until you drag the transcript, so a reply that arrives while it scrolls to your message, or as the keyboard and "Read by" line settle, is shown instead of counted under "New messages". On Android it also stays at the bottom when the typing row appears.
- Chat shows day separators and times in the phone's timezone. Laravel apps usually run in UTC, which put every time off the phone's clock. The new `timezone` attribute sets another zone.
- The iOS photo viewer marks itself modal, so VoiceOver stays out of the conversation behind it.

## 1.3.0-beta1 - 2026-11-28

### Added

- Chat, `<firstlight:chat>`, and Chat Composer, `<firstlight:chat-composer>`: a native conversation with grouped bubbles, photos and files, delivery and read receipts ("Read by Sam and 2 others" in groups), typing, older history, and a windowed mode for chats of any length. The composer grows with its text, attaches photos, camera shots and files, and sends a throttled typing event. PHP owns every message; the controls report reads, retries, actions and file opens. See [Chat](https://firstlightui.dev/docs/components/chat).

## 1.2.0 - 2026-11-28

Landscape and iPad support, from a landscape pass on iPhone, iPad Air and Pixel 9 Pro, the Reorder List, and a starter that builds a new app from a description.

### Added

- Reorder List, `<firstlight:reorder-list>`: people put items in their own order, optionally across named sections such as "Tab bar" and "More", by dragging or with VoiceOver and TalkBack actions. Locked items stay put, and PHP stays authoritative over the order. See [Reorder List](https://firstlightui.dev/docs/components/reorder-list).
- Date Picker `first-day-of-week` (`monday` … `sunday`) sets the weekday the calendar starts on.
- Android tab bar: select it with `TabBar::make()->presentation('firstlight:tabs')`. It hides while the keyboard is up and becomes Material's short bar on short screens such as a phone in landscape. iOS keeps the system tab bar. See [Support landscape and iPad](https://firstlightui.dev/docs/how-to/support-landscape-and-ipad).
- The `firstlight-init` skill starts a new app from a description. It proposes tabs or a single stack, recipe screens and NativePHP plugins, then collects the app name, app ID, brand colour, icon, splash, locale and minimum OS, writes the plan to `firstlight-starter.json`, and builds only after the developer confirms. It picks plugins from `resources/starter/plugins.json`, which lists what each Firstlight, NativePHP and community plugin does on iOS and Android and which Firstlight features make a plugin unnecessary. Free plugins are included when the app needs them; paid plugins are only offered and installed after a yes, and the app works without them; community plugins come with a no-warranty notice. Without a NativePHP plugins licence, an accepted paid plugin is left out and `STARTER.md` gives the steps to buy and add it.
- `php artisan firstlight:starter` builds the confirmed plan, so the skill or a developer gets the same app every time. It checks the whole plan first and lists every problem, such as an app ID Android or iOS would reject, a brand pair under 4.5:1 contrast, or a model whose table Laravel already uses. It then installs and registers the accepted plugins, restoring `composer.json` and `composer.lock` when a paid one is refused; writes the app identity, theme, timezone and permission text; draws a placeholder icon and splash; and writes the layout and, from recipe templates, the searchable list, detail, form, kept-drafts edit and settings screens for each record, with their model, migration, factory, Policy, seeder and Pest tests. Recipes without a template are listed in `STARTER.md` to build next. Running it again keeps files you have changed unless you pass `--force`. In a tab layout the selected tab takes the brand colour, in light and dark mode.
- `bin/check-plugin-index` compares the plugin index with the NativePHP plugin repository, Packagist and each free plugin's `nativephp.json`, and with `--site=` the website's plugin list, and lists every difference: a paid plugin that went free, a free one now sold, a preview plugin that has shipped, or an iOS or Android minimum that changed. It needs the network, so it is not part of `composer test`. A paid plugin that is on sale before the NativePHP plugin repository serves it, such as Share Sheet today, stays `preview`, so the skill mentions it and never installs it.
- A "Start a new app" guide walks through the starter from `composer create-project` to running on a device. `bin/check-starter-apps` builds four fixture plans (offline field service, a private journal with an app lock, event check-in for thousands of attendees, and a Polish settings-first utility) into fresh Laravel apps, runs each app's tests and, with `--android`, checks an unsigned release APK.

### Changed

- Requires NativePHP Mobile 4.9 and Mobile UI 0.11. Run `composer update` and `php artisan native:install --force` after upgrading. NativePHP 4.9 passes each action's source ([mobile-air#681](https://github.com/NativePHP/mobile-air/pull/681)) and runs every handler through one seam, where Firstlight now records validation alerts, including for a hand-thrown `ValidationException`.
- `firstlight-init` starts a new app from `laravel/laravel` with Pest, not from `nativephp/mobile-starter`, whose current release requires NativePHP Mobile 3.

### Fixed

- Date Picker: the calendar starts weeks on the device's first weekday, such as Monday in Australia. On iOS it always started on Sunday; on Android it now also follows the device's first-day-of-week setting with any `locale`, and its weekday names follow `locale`.
- Date Picker and Time Picker:
  - On iPad, the popover shows Cancel and Confirm in both orientations, including for fields near the top of the screen.
  - On Android in landscape, the header sits beside the calendar and the time beside the clock dial, as in Android's own landscape pickers, in a dialog that fits the screen and scrolls, with Cancel and Confirm always visible, instead of being clipped.
  - Navigating straight from one picker screen to the other no longer crashes. A picker ignores another control that reuses its node ID after navigation.
- Media crop: in landscape the controls sit beside the image on both platforms. On iOS the black surround no longer reaches the title bar, which hid the "Crop" title.
- Code Editor on iPhone: when the keyboard opens, the caret's line scrolls into view even when the whole editor doesn't fit.
- Confirmation Dialog on iPad: a centred alert with both actions, instead of a popover with no Cancel pointing at nothing. Media's source chooser points at the Choose button.
- Transient Feedback: the Android snackbar sits above the tab bar instead of over it. On iOS the toast stays inside the side safe areas and is at most 560 pt wide on iPad.
- `firstlight-init` sets the app timezone through `config('app.timezone')`, which Laravel's default `config/app.php` hard-codes to UTC, so Date and Time pickers now follow the timezone the developer chose.

## 1.1.1 - 2026-11-20

### Fixed

- iOS apps build with Xcode 16.4 to 26.6. 1.1.0 needed Xcode 27: on Xcode 26 the Toolbar failed with "static method 'buildExpression' requires that 'ToolbarItem<(), some View>' conform to 'View'", because `ForEach` is toolbar content only in the iOS 27 SDK, and on Xcode 16 the Code Editor used `UIGlassEffect` without a compiler check. Built with Xcode 26, the Toolbar keeps its iOS 26 glass group, separate primary action, badge values and in-place updates. Builds with Xcode 27 are unchanged.
- Toolbar Item docs: iOS 26 does not draw the toolbar badge, only iOS 27 and later do. The docs said iOS 26 and later. VoiceOver on iOS 26 still reads the count.
- `bin/typecheck-ios` typechecks the iOS sources with every installed Xcode, so a newer-SDK symbol is caught before release.

## 1.1.0 - 2026-11-19

First stable 1.1 release. It includes every change from 1.1.0-beta1 to 1.1.0-beta12 below, plus these fixes.

### Fixed

These come from the iOS device pass on an iPhone 16 Pro running iOS 27.0.1.

- Icon Button and List Item: a disabled or loading control no longer reaches PHP when tapped. Mobile's tap gesture fired the press anyway; Firstlight now publishes no press callback while the control can't be pressed. This applies on both platforms.
- Slider: values reach PHP rounded to the precision of `min` and `step`. A `0.1` step used to arrive as `0.30000001192093`, because the native value is 32-bit.
- Data freshness: "Updated N minutes ago" now updates while the screen stays open. It used to change only on the next render.
- Text Field on iOS:
  - The trailing clear button and trailing actions respond across their whole 44 pt target. They used to respond only on the glyph, so Email and Search clear and the Recipient action seemed to do nothing.
  - Clear and password reveal keep the field focused, and reveal no longer sends a `blur` field's value to PHP early.
  - `readonly` fields reject edits and show no keyboard, while text can still be selected and copied.
- Search Field on iOS: clearing a focused field keeps the keyboard up. At the largest text sizes, text no longer sits under the magnifier.
- iOS at accessibility text sizes:
  - Text Area grows its line height with the text.
  - List Item monograms show their initials instead of an ellipsis.
  - Select and Date Picker chips stack their label, value and chevron instead of breaking words.
  - The Activity Indicator keeps its size beside long text instead of drawing over it, on both platforms.
- iOS with Increase Contrast: Text Field and Text Area draw a visible outline.
- Pill Group on iOS: in right-to-left languages, wrapping groups start from the right edge.
- Switch on iOS: the whole row toggles, as on Android, so a switch without a label has a full-width 44 pt target instead of only its 51×31 pt track.
- Stepper on iOS: each segment is a 44 pt target. A tap just above or below the 32 pt system stepper steps by the half it lands on, and VoiceOver reads the stepper's name once.

These come from the Android device pass on a Pixel 3 running Android 12.

- Text Field and Text Area on Android: `readonly` text can be selected and copied. The field dropped every selection change along with edits.
- Alert Dialog and Confirmation Dialog on Android: a long message scrolls instead of being cut off at large text sizes.
- Date Picker and Time Picker on Android: on screens narrower than 392 dp the dialog fits the screen and keeps Confirm visible. The calendar becomes Material's date entry and the clock dial its time entry.
- Android at large text sizes:
  - List Item moves trailing text under the supporting text, as it already did for a trailing status, so neither breaks mid-word.
  - Stepper puts its label on its own line above the buttons when one of its words, counting a hyphenated word as one, wouldn't fit beside them, so it no longer breaks mid-word, including at Android 12's largest font scale of 1.3 on a narrow screen.
  - Button labels that would run past the button's edge are scaled down just enough to fit, though never below the default size. Mobile UI draws button labels on one line, so they can't wrap.
- Android with high contrast text:
  - Text Field, Text Area, Select and Checkbox outlines use `on-surface-variant` when the theme's `outline` has less than 3:1 contrast with the surface.
  - Disabled Choice Group options and disabled Stepper buttons fade, where Android had redrawn them in full black.
  - The Media crop frame has a visible edge on light and dark photos.
- Android in right-to-left languages: forward and back chevrons and arrows in Button, Icon Button and List Item point the other way. Material's icon font doesn't mirror them.

### Changed

- Bottom Sheet and Modal: when a screen opens another screen while one is open, Firstlight runs its `@dismiss` handler, so going back no longer shows it again. This includes navigation from deep links and app shortcuts. Before, the farewell frame closed it but left the bound visibility property `true`. To show it again on return, set the property in `onResume()`.
- Settings screen recipe: Digest is a text label with a `chip` Select on the trailing edge, so it reads as a settings row rather than a form field.

### Known issues

- Toolbar on iOS 26 and later: at the accessibility text sizes the system bar-button badge grows with the text and can cover its item's icon. iOS draws and sizes this badge itself, and capping Dynamic Type in SwiftUI does not reach it on a device. Firstlight keeps the system badge for now; see [Toolbar Item](docs/components/toolbar-item.md#badges).

## 1.1.0-beta12 - 2026-11-15

### Fixed

- Toolbar on Android: the primary action's floating action button takes the theme's `primary` and `on-primary` colours. It used Material's `secondaryContainer`, which Native UI never maps from the app's theme, so it drew Material 3's baseline lavender in every app.

## 1.1.0-beta11 - 2026-11-15

### Added

- Bottom Sheet: `title` draws the sheet's heading the way each platform draws its own sheets. iOS puts the content under an inline navigation bar with the title and the system close button, which runs `@dismiss` like a swipe down; Android shows Material 3 `titleLarge` heading text under the drag handle, with no close button. `close-label` sets the close button's VoiceOver label, which defaults to the new translated `firstlight::chrome.close` string. Drop any title row you authored inside the sheet. Mobile UI 0.10 added `title` to its own Bottom Sheet, so Firstlight's inherited it; Firstlight's renderers now draw it.
- List Item: `navigates` marks a row that opens another screen. iOS draws its system disclosure chevron after any trailing text or status; Android draws nothing, because Material 3 list rows show no chevron. Use it in place of a `chevron-right` trailing icon, which it cannot be combined with. `make:firstlight-screen --list` rows set it.

### Changed

- Requires `nativephp/mobile-ui` `^0.10`. Mobile UI 0.10 fixes the Android Modal's status-bar icons, which drew white on a light modal, and gives the iOS ghost button a 44 pt target, among other fixes. Run `composer update` and `php artisan native:install --force`.
- Icon Button: an icon button with no `variant` is now `ghost`, a plain icon in the primary colour, like Material 3's standard icon button and an iOS plain button. It was `primary`, a filled circle. Set `variant="primary"` on a screen's one main icon action to keep the filled look. Targets stay at least 44 pt on iOS and 48 dp on Android.
- Button on iOS: `secondary` draws as SwiftUI's `.bordered` style, a light tint of the secondary colour with the label in that colour, which is Apple's emphasis for secondary actions. It was a second filled button. Android's tonal button is unchanged, and glass secondary buttons keep Liquid Glass.
- Icon Button on Android: icons are drawn at their size's glyph size (16, 20 or 24 dp). They were drawn at 24 dp inside smaller boxes, which clipped the bottom of glyphs such as share and lock and made `lg` no larger than `md`.
- Search Field: an omitted `autocapitalize` now means `none` on both platforms, as in the system search bars. iOS capitalised the first letter before, and Android capitalised sentences.
- Search Field on Android draws a Material 3 search bar: a filled `surface-variant` pill at least 56 dp tall with no outline. It was an outlined field shaped like a pill.
- The searchable-list how-to searches from the navigation bar with Mobile's `NavBarOptions::searchBar()`, as both platforms do for a screen's main search, and centres its no-results state as a headline and a hint. Rows in the how-tos use `navigates`.
- The `building-firstlight-screens` skill now has a Platform conventions section citing Apple's Human Interface Guidelines and Material 3, covering targets, tabs, nav-bar search, `navigates` rows, icon buttons, empty states, colour and text scaling. `firstlight-init` offers three to five tabs and suggests a segmented control for two destinations.

## 1.1.0-beta10 - 2026-11-14

### Added

- Toolbar: `<firstlight:toolbar>` with up to five `<firstlight:toolbar-item>` icon actions and one `primary` action, for a screen's bottom row of actions, such as the one in Notes. Items take `menu`, `badge`, `disabled` and `haptic`. On iOS they join the navigation stack's own bottom toolbar, which iOS 26 draws as a Liquid Glass group with the primary action in its own glass. On Android Firstlight floats a Material 3 floating toolbar with the primary action as its FAB, and hides it while content scrolls down. Needs a native-chrome layout, the default in NativePHP Mobile 4.8, and on a tab's root screen `$hidesTabBar`, because iOS draws the tab bar over the bottom toolbar.

### Changed

- Requires `nativephp/mobile` `^4.8`. Mobile 4.8 closes Firstlight's Bottom Sheets and Modals when a screen navigates away, which Firstlight did itself before, and Connectivity now hears only core's `AppForegrounded`, not App Guard's `Foregrounded`.
- `FirstlightUI\NativeComponent::back()` takes Mobile 4.8's optional `$transition`.
- A Bottom Sheet's pinned footer needs no background of its own. On iOS 26 and later it is a system safe-area bar, so body content that scrolls under it blurs away, as under Apple's toolbars, instead of showing through behind the footer. Before iOS 26 Firstlight fills it with the theme surface. Footers that paint `bg-theme-surface` still work but show an opaque band across the glass sheet on iOS 26 and later.

## 1.1.0-beta9 - 2026-11-14

### Added

- Button and Icon Button take `glass="regular"` or `glass="prominent"`, which draws them in Liquid Glass on iOS 26 and later. Prominent glass is filled with the variant's colour; regular glass keeps a system label colour, so it stays legible over light or dark content. Use it for actions that float over content. Earlier iOS and Android keep the variant's usual look. The Mobile UI `glass` class stays unsupported.

### Changed

- On iOS 26 and later, Firstlight's floating surfaces use Liquid Glass, as Apple's own do: Bottom Sheet is the system glass sheet instead of an opaque surface, and Buttons and Icon Buttons in its footer take glass; Transient Feedback is a glass notice with glass buttons, tinted for a warning; and the Date Picker, Time Picker and Media crop sheet actions are glass buttons. Segmented and Tabs show the system's selected segment, which becomes a glass lens while dragged, instead of a primary-coloured fill. Earlier iOS and Android are unchanged. Reduce Transparency and Increase Contrast apply automatically.

## 1.1.0-beta8 - 2026-11-13

### Added

- Haptics. Success, warning and danger Feedback play the matching haptic when a tap, change or submit sent them, and a press or submit that leaves validation errors plays error. One interaction plays one outcome, the strongest. On Android, Switch, Checkbox and Pill Group play toggle haptics; Segmented, Tabs and Stepper play selection; and a stepped Slider ticks. iOS keeps its system haptics. Buttons stay silent unless they set `haptic`, such as `haptic="keypress"` on a PIN keypad, which plays on the device as the tap lands. `Haptics::success()`, `play()`, `impact()` and `setEnabled()` play from PHP or turn haptics off, `Feedback::...->withoutHaptic()` and `haptic="none"` keep things silent, and `Haptics::fake()` records them in tests. Every haptic is the platform's own pattern and follows the system haptics setting. See [Play haptics](docs/how-to/play-haptics.md).

## 1.1.0-beta7 - 2026-11-13

### Added

- `Connectivity` says whether the device is offline and writes one line for the nav bar subtitle: `Offline`, `Offline · 3 waiting to sync`, `Syncing 3 changes…`, or `1 failed to sync`. Apps show their own write queue through the `PendingChanges` interface and `Connectivity::pendingUsing()`, and report a finished drain with `Connectivity::syncFinished()`, which shows `Synced 3 changes.` and a `Review` action for failures. Firstlight owns no queue and never fetches. See [Show connectivity and refresh on reconnect](docs/how-to/show-connectivity.md).
- `TracksFreshness` screens get a `revalidate()` hook. Firstlight calls it when the device comes back online, after asking the app's queue to sync once, and when the app returns from the background after longer than the screen's shortest freshness window. It uses `nativephp/mobile-network`'s `NetworkStatusChanged` and core's `AppForegrounded` when those exist, App Guard's `Foregrounded` until then, and re-reads the network when a screen opens or is shown again.
- `Connectivity::fake()` drives offline, online and foreground returns in tests.
- `Chrome::choice()` resolves counted chrome strings with Laravel plural forms. The nine connectivity and sync strings are in every shipped locale.

### Changed

- `TracksFreshness` notices read offline state through `Connectivity`, so once a `NetworkStatusChanged` event has arrived they need no bridge call.
- The `TracksFreshness` notice for offline with nothing cached, `You're offline. This will load when you're back online.`, uses the neutral tone instead of info. Callout's info tone uses the theme's primary colour, so in an app with a red brand colour it read as an error.

## 1.1.0-beta6 - 2026-11-13

### Added

- `TracksFreshness` tells users how old each dataset on a screen is, in a Callout above it: `Updated 12 minutes ago`, or `Updated at 2:05 PM` after an hour; `Showing data from 2:05 PM` while the device is offline; and `Couldn't refresh.` or the app's reason with a `Try again` action that calls the screen's retry method. The screen reports what it shows with `freshness($key, freshFor:)->showing()`, `refreshing()`, `refreshed()` and `failed()`, and includes `firstlight::native.freshness`. Firstlight never fetches. Offline notices need `nativephp/mobile-network`; without it the device counts as online. The trait is opt-in. See [Show data freshness](docs/how-to/show-data-freshness.md).
- `Chrome::string()` takes `:name` replacements, and the eight freshness strings are in every shipped locale.

## 1.1.0-beta5 - 2026-11-13

### Added

- `KeepsDrafts` keeps a screen's unsaved changes when it closes, by Back, an edge swipe, or any other way, and restores them when it reopens with a `Restored your unsaved changes.` message and a `Discard` action. A draft edited from an older version of the record isn't restored over the new one; a held warning offers `Restore anyway`. Drafts stay in memory, per screen and per `Drafts::scopeUsing()` scope, and `Drafts::flush()` forgets them on logout. The trait is opt-in. See [Keep drafts across navigation](docs/how-to/keep-drafts.md).

### Changed

- Media's `@clear` is declared in `nativephp.json` as an `element_events` name, which NativePHP Mobile 4.7 compiles itself. Firstlight's precompiler no longer rewrites `@clear` by hand. Views need no change.

## 1.1.0-beta4 - 2026-11-11

### Fixed

- iOS Bottom Sheet now keeps a 16 pt band for the drag indicator above its content, as Material's drag handle does on Android. Content used to start at the top edge of the sheet, so a heading with the usual `p-4` padding sat 9 pt under the indicator and inside the curve of the top corners. The gap under the indicator now matches the gap above it, and authored padding starts below that. Side insets are unchanged, and sheets are 16 pt taller.

## 1.1.0-beta3 - 2026-11-10

### Fixed

- iOS Tabs is now drawn at least 44 pt tall, as documented. Like Segmented before 1.1.0-beta2, SwiftUI sized its hosted `UISegmentedControl` from the 31 pt intrinsic height and ignored the height constraint and `minHeight` frame, so the tabs and their touch area stayed at 31 pt.

## 1.1.0-beta2 - 2026-11-10

### Added

- Segmented and Pill Group accept `size="md|lg"`. `md` is the default and keeps existing controls unchanged in size apart from the iOS fix below. `lg` is as tall as a Button with `size="lg"` (54 pt on iOS and 48 dp on Android at the default text size), with one step larger labels, and grows with Dynamic Type and Android font scaling as that button does. Other values are rejected.

### Fixed

- iOS Segmented is now drawn at least 44 pt tall, as documented. SwiftUI sized the hosted `UISegmentedControl` from its 31 pt intrinsic height and ignored both the height constraint on the control and the enclosing `minHeight` frame, so the control and its touch area stayed at 31 pt on iOS 18 through 27. The control now reports its minimum height to SwiftUI directly.

## 1.1.0-beta1 - 2026-11-10

### Added

- Custom icons: Button, Icon Button, List Item (leading and trailing icons, swipe actions and context menus), Pill Group options, Status Label and Text Field draw NativePHP custom icons (`custom:<name>`, built from `resources/icons/<name>.svg`) on iOS as well as Android. A build without the icon, such as Jump, shows the system icon with the same name.
- `php artisan firstlight:icon` installs SVG icons into `resources/icons` from any Iconify set (`lucide:rocket`, `heroicons:bell-solid`, `tabler:plant-2`, `fa7-solid:mug-hot`), from Font Awesome Pro with `FA_API_TOKEN` (`fontawesome:light/rocket-launch`, `fontawesome:sharp/solid/house`), or from a file path or URL. It checks each SVG with NativePHP's converter before writing it, skips icons that are already installed unless you pass `--force`, and records each icon's source in a comment. See [Use custom icons](docs/how-to/use-custom-icons.md).
- Recipe: Build an app lock screen. It hides the app in the app switcher, locks after time in the background, and unlocks with Face ID, Touch ID, or a fingerprint, using `firstlightui/app-guard` and `nativephp/mobile-biometrics`.

### Fixed

- iOS Text Field and Status Label resolve icon names through NativePHP like Button, Icon Button and List Item, so shared names such as `search` show their SF Symbol instead of nothing. Bare names NativePHP maps, such as `lock` and `star`, now show the same filled symbol (`lock.fill`, `star.fill`) as in those controls; dotted SF Symbol names such as `star.circle` are unchanged.

### Changed

- `illuminate/http` is now a runtime dependency, for `firstlight:icon`. Laravel applications already include it.

## 1.0.0 - 2026-10-31

### Added

- Pill Group: options accept `icon`, `icon-ios`, and `icon-android`; `scrollable` shows the pills in one horizontally scrolling row; `collapse-labels` shows only the icon of unselected pills and reveals the selected pill's label; and `tone="primary|accent|success|warning|danger"` sets the selected pill's colour from the theme while unselected pills stay uniform. Existing groups render unchanged. Group-level `icon` is still rejected, now with guidance to put icons on options.

### Changed

- `nativephp/mobile-ui` 0.9.0 is now on Packagist, so apps no longer need the VCS repository workaround from RC12. Install with `composer require firstlightui/nativephp`; the `@RC` stability flag is no longer needed.
- Require iOS 18.2+. Android remains API 29+, with NativePHP Mobile `^4.7.0` and Mobile UI `^0.9.0` as the dependency floor. Regenerate native projects with `php artisan native:install --force` and rebuild the host applications after updating Composer dependencies.
- `ValidatesFields` now composes upstream `ValidatesInput` and shares the `FieldErrors` render scope with Mobile UI controls. Existing Form Request sources, Media conversion, `$errorBag`, summaries, and accessibility announcements remain available; views also receive upstream's `$errors`.

### Fixed

- Android Text Field, Text Area, Search Field, and Code Editor register Mobile's focused-input flush hook so pending blur/debounce text posts before a separate Button or Icon Button press, including accessibility activation, without a duplicate debounce event.
- Navigation farewell responses close Firstlight Bottom Sheets and Modals, including nested overlays, without changing their bound visibility properties or retained Element trees.
- Field-only validation through an interaction preserves other fields' errors. Deferred listeners and drag-end callbacks retain validation messages and announcements instead of opening the error overlay.

### Qualification

- Verified on physical iOS and Android devices, including VoiceOver on iOS. Spoken TalkBack output and soak/performance testing have not been recorded.
- Response revisions remain required: Mobile 4.7's frame-fingerprint optimisation does not resolve identical-response suppression.

## 1.0.0-RC12 - 2026-10-30

### Changed

- Firstlight now requires `nativephp/mobile` `^4.7` and `nativephp/mobile-ui` `^0.9`.

### Fixed

- Blade: on `nativephp/mobile` 4.7, a nested container such as a `list-section` inside a `list`, or an `<x-*>` Blade component inside a sheet, modal or list, no longer fails to compile with app.debug on. With debug off it no longer logs a false unknown-element report. Firstlight passed already-compiled component tags through NativePHP's new unknown-tag check.

### Known issues

- `nativephp/mobile-ui` 0.9.0 is tagged on GitHub but not yet on Packagist. Until it is, installing this release needs a VCS repository for `https://github.com/NativePHP/mobile-ui.git` in the app's `composer.json`.
- Android: on the Pixel 9 Pro emulator (Android 16 arm64), NativePHP 4.7's PHP binaries (OpenSSL 4.0.3) crash with SIGILL in `OPENSSL_cpuid_setup` before any PHP runs. This is upstream and has not been checked on physical devices. iOS is verified.

## 1.0.0-RC11 - 2026-10-29

### Fixed

- iOS Bottom Sheet: with `pinned-footer`, the footer now keeps its own height pinned at the bottom of the sheet. Before, the Mobile UI column inside the footer took the full proposed height, squeezing the body's scroll view to a sliver so only the footer showed, at the top of the sheet. The detent still covers both body and footer.
- iOS Select and Date Picker: `variant="chip"` draws its own filled capsule, so select chips no longer render without their fill (the `Menu` trigger did not reliably adopt the bordered style, most visibly on a sheet's first open). Chips also keep their intrinsic width instead of wrapping letter by letter when a row is too narrow.
- Android Choice Group: selected `variant="tiles"` tiles, and the radio and checkbox marks in both variants, use the theme's `primary` colour, as on iOS, instead of Material's default lavender `secondaryContainer`.
- Callout: the `action-label` action is drawn as an outlined, tone-tinted button on iOS and Android instead of bold text that did not look tappable.
- Android Select: the primary focus outline shows only while the menu or search dialog is open, instead of staying on the field after it closes.

### Known issues

- Mobile UI iOS ignores `flex-wrap` on `native:row`, so a row of chips stays on one line and overflows rather than wrapping. This is upstream: `nativephp/mobile` 4.6.1 `FlexContainer.swift` stores `wrap` but never reads it (Android wraps). Firstlight chips now refuse to shrink below their intrinsic width.

## 1.0.0-RC10 - 2026-10-29

### Added

- List Item: `leading-label` for identifiers such as bed numbers, `trailing-status` with semantic tones, and `provisional` / `pending-removal` states. Nonnormal states require an authored `state-label` for assistive technology and do not disable row actions.
- Choice Group: `variant="tiles"` with optional option `prefix` and `supporting` text for rich single- or multi-select grids. Stable values and server-authoritative selection are unchanged.
- Select and Date Picker: `variant="chip"` for compact native triggers. Date Picker also accepts `display-text` for an accepted chip date without replacing its canonical value or spoken date.
- Bottom Sheet: `pinned-footer` keeps the final direct child visible while the preceding content scrolls. At least two direct children are required.
- Text Field: `helper-tone="success|warning|neutral"` for supporting guidance; validation errors still take precedence.
- Documentation and showcase examples for the new variants and for comparison/read-only summaries composed from existing native text and Status Label controls.

### Fixed

- Android Bottom Sheet: content taller than the screen scrolls instead of being clipped, including sheets without a pinned footer. Existing authored scrolling containers retain a bounded viewport instead of nesting inside another vertical scroller.
- List Item: trailing statuses stack below the headline and supporting text at accessibility text sizes instead of squeezing the row text.
- Package tests: the manifest version assertion matches the release, the iOS test theme supplies its success colour, and iOS 27 Date Picker references include RC8's intentional theme-primary picker tint.

### Qualification

- This remains a prerelease, not a completed catalogue/alpha qualification. Full NativePHP consumer-host builds, new-state native documentation capture matrices, touch/swipe and spoken screen-reader checks, physical-device checks, and wider soak/performance evidence remain outstanding. Existing test-host diagnostics and the largest-text Date Picker Confirm wrapping remain unchanged.

## 1.0.0-RC9 - 2026-10-26

### Changed

- Transient Feedback: timed feedback with an action, such as `Feedback::success('Resolved')->action('Undo', 'undo')->send()`, now shows the same dismiss control as held feedback (× with the package chrome labels `Dismiss` / `Dismiss feedback`) beside its action on iOS and Android. Before, such a notice covered the bottom action bar and tab bar until it timed out. The timeout still applies. Pressing the control dispatches `FeedbackDismissed` with `FeedbackDismissReason::Manual`, as held feedback already does. Timed feedback without an action is unchanged, and there is still no swipe-to-dismiss or duration option.

## 1.0.0-RC8 - 2026-10-26

### Security

- Firstlight now requires `nativephp/mobile` `^4.6.1`, the release that fixes NativePHP's October 2026 advisories (async task bridge code injection, object instantiation through `/_native/api/events`, unconfined `File.Move`/`File.Copy`, unauthenticated async payloads, `/_assets` path traversal, and Android cookie logging) and ships PHP runtimes patched for CVE-2026-109618 and CVE-2026-109619. Firstlight itself calls none of the affected bridge functions, and its Feedback events are dispatched in PHP, not through the events endpoint. Apps must still run `php artisan native:install --force`, rebuild and ship a new store release; see [NativePHP's post](https://nativephp.com/blog/our-first-security-advisories-and-this-weeks-php-cves).

### Added

- Packaged translations of the chrome and validation-summary strings for German, Spanish, French, Italian, Japanese, Dutch, Polish, Brazilian Portuguese and Simplified Chinese. Apps whose locale matches one of these get translated Confirm/Cancel, clear, password-reveal, Media and Code Editor labels and error summaries without publishing anything. The translations were machine-drafted and still need native-speaker review.
- Recipes for a large list screen (`native:virtual-list` with Firstlight List Item rows and one query per visible window) and a photo upload screen (a cropped Media field validated with Laravel rules and saved to a model on Save). Each runs unchanged in the showcase app with tests. The paginate-lists and List pages now recommend a virtual list for thousands of local records and pagination for remote data.
- Text Field `mask`: a display-only input pattern such as `mask="#### #### #### ####"`. `#` is a digit, `A` a letter and `*` either; other characters are literals inserted as the person types. The bound value, `@change` and `@submit` receive only the slot characters, for example `4111111111111111`. Characters that fit no slot are dropped, input stops when the pattern is full, and paste accepts raw or formatted text. The mask never changes the keyboard, and it cannot be combined with `secure`. See the [input masks addendum](spec/designs/2026-10-25-firstlight-text-field-masks-design.md).
- Media: the crop sheet can pan. Drag the photo to choose which part to keep, pinch or use the zoom buttons to zoom, and the region stops at the photo's edges at any zoom. VoiceOver and TalkBack get Move crop left, right, up and down actions, with the labels in package chrome for every shipped locale. Confirm stores exactly the region the sheet shows; it was always the centred region before.

### Fixed

- Android Text Field: external width and flex utilities apply to the complete field, so a `flex-1` field shares a row with a trailing Icon Button instead of consuming its space. Text Field on both platforms also applies a pending PHP value on blur without echoing it, while a newer local edit supersedes the pending value; a PHP-cleared draft no longer reappears after send.
- Icon Button: presses dismiss the focused input through NativePHP's keyboard policy. On iOS this flushes pending Firstlight `.blur` and `.debounce` edits before dispatching the press; Android applications should continue using live models for separately submitted fields.
- iOS Text Field and Text Area: padding participates in the input's focus target. Text Field number, decimal and phone keyboards include a localized Done accessory that commits, submits and dismisses, including for masked input.
- iOS Text Field: focus uses the enclosing Mobile UI scroll proxy after keyboard presentation. Masked numeric input retires its Done accessory before resignation, preventing the next field's keyboard inset from losing the accessory height.
- iOS Button: flex growth and fixed or percentage widths expand the native button label into the host's allocation without changing the outer layout constraints.
- iOS Date Picker and Time Picker: the presented native picker uses the theme primary tint instead of the system blue.
- Android List Item: the combined accessibility description preserves existing sentence-ending punctuation instead of adding a second full stop between the headline, supporting text and hint. Explicit labels follow the same rule; iOS already separates its label and hint without this duplication.
- iOS Text Field, Text Area, Code Editor, Media, Date Picker and Time Picker fill with the theme's `surface-variant` instead of the system `secondarySystemBackground`. In dark mode the system grey sat darker than a navy theme background and did not match Android, which already uses theme colours.
- Docs: every recipe gives its screen root and its lists `bg-theme-background`, and the theming page explains why. On iOS a root column, scroll view or list without a background class paints the system background, pure black in dark mode, so recipe screens did not match the theme.
- Media: image mode now shows a thumbnail of the chosen photo instead of a generic photo icon. The renderers were given `Storage::url()`, which on `mobile_public` is an `_assets` URL that only the WebView serves, and never loaded it. The field now publishes the file's local path, and iOS (ImageIO) and Android (`BitmapFactory`) decode a subsampled thumbnail off the main thread. Disks without a local driver keep the icon.
- Media: a validation error for the field's `native:model` property now shows under the field. Media requires `@change`, whose callback replaced the model-sync callback that the error binder read the field name from, so errors appeared only with an explicit `error-for`. Any Firstlight field with both `native:model` and `@change` is fixed the same way.
- iOS Button: a `ghost` button now has a 44-point minimum touch target. Mobile UI's plain ghost style only responded to taps on its text, about 19 points tall. Other variants and Android are unchanged.
- Android Button: TalkBack now announces every Button as a button with its label and hint. NativePHP's press handler wrapped the Material 3 button in a role-less clickable, so TalkBack focused a plain view. Drawing and touch handling are unchanged.

## 1.0.0-RC7 - 2026-10-24

### Added

- Button accepts the shared icon contract overrides `icon-ios`, `icon-android`, `icon-trailing-ios` and `icon-trailing-android`, plus their camelCase aliases. Before, they were silently ignored, so a shared name that NativePHP's iOS icon helper cannot resolve, such as `chevron-right`, left the iOS button without a glyph.

### Changed

- Documentation now presents Firstlight as the app-shell layer for NativePHP. The four recipes lead the documentation index, a new "Build with a coding agent" page covers the Boost guideline, skills, and `llms.txt`, the concept page states what Firstlight is not, and the accessibility page leads with what users get and its verification status.
- `llms.txt` opens with the documentation index's description and lead text and groups pages under the index's sections. `llms-full.txt` opens with the same description.

### Fixed

- iOS Confirmation Dialog: on iOS 26 the dialog showed as a popover at the top leading edge over the navigation title, without its cancel action. It is now a UIKit action sheet that always shows both actions. It is anchored only at regular width (iPad). Callbacks, copy updates and programmatic closure are unchanged.
- iOS Media: the Choose/Replace button and the crop sheet actions use the theme primary instead of the system blue.
- Android Checkbox: a disabled checkbox now dims its label and helper with the 0.38 disabled-content alpha, as Stepper does.
- iOS Search Field: a disabled field now dims its text and search glyph. Before, only Android dimmed them.
- Docs: the Modal and Bottom Sheet examples use a real heading (`native:text` at title weight) instead of a Status Label, which read as a badge. The Progress examples set `class="w-full"`, because Android otherwise keeps the Material default track width.
- `bin/check-component` takes the documentation, screenshot and review slug from the manifest type, so List (`ListContainer`) is checked against `list`, not `list-container`.
- `spec/screenshots.json` captures List Section from its own showcase route instead of reusing `/captures/list`.
- The Boost guideline, the `firstlight-init` and `building-firstlight-screens` skills, and `llms.txt` linked to `https://firstlightui.dev/how-to/...` and similar paths, which return 404. They now link to `https://firstlightui.dev/docs/...`.

## 1.0.0-RC6 - 2026-10-24

### Fixed

- Slider: a fractional step such as `0.1` no longer breaks the screen after a drag. The renderer sends its value back as a 32-bit Float (0.3 arrives as 0.30000001192…), which the strict step-grid and bounds checks rejected on the next render, so PHP showed the error screen. The iOS slider could then take props from an unrelated error-screen node with the same id, which is the likely cause of a reported TestFlight crash. Values from the renderer now get Float round-trip tolerance, authored off-grid values are still rejected, and on both platforms a slider takes new props only from a `firstlight.slider` node.
- iOS Date Picker and Time Picker: on iPhone the calendar or time wheel now opens in a sheet sized to its content instead of a full-height sheet. The sheet's detent is the measured height of the picker and its Cancel and Confirm actions, so it grows with Dynamic Type and falls back to the large detent only when the content needs it. iPad keeps its popover. A compact popover was tried and rejected: UIKit shrinks it to the space on one side of a mid-screen trigger and clips the month header and actions. Cancel and Confirm, dismiss-to-cancel, min/max bounds, accessibility and validation focus are unchanged. Android is unchanged.
- iOS Segmented: inside a native list (for example a `native:list-section` row), the selected segment now slides to the new option instead of jumping to it. UIKit runs the selection animation in the control's next layout pass, and the list ran that pass while it re-sized the row with animations disabled. The control now finishes that layout pass as soon as the selection changes. Segmented controls outside lists, and Android, were not affected.

## 1.0.0-RC5 - 2026-10-24

### Changed

- iOS XCTest: snapshot references are now kept per iOS major version. iOS 26 keeps the existing `tests/ios/__Snapshots__` set unchanged, and a new `tests/ios/__Snapshots__iOS27` set was recorded on an iPhone 17 Pro / iOS 27.0 simulator. The suite passes on both runtimes. Any other runtime fails with a message to record a set. `TEST_RUNNER_FIRSTLIGHT_RECORD_SNAPSHOTS=1` records only the running runtime's set.

### Fixed

- Android Stepper: the decrease and increase actions are now Material 3 outlined icon buttons with Remove and Add icons, instead of bare `−` and `+` text with no container. The value is centred between them, and the label shares their row with the controls at the trailing end, as on iOS. The row mirrors in right-to-left layouts, icons stay 24 dp at large font scales, and a disabled Stepper dims its label and helper. The public API, accessibility semantics, and min/max/disabled behaviour are unchanged.
- iOS: going back from a pushed screen in a native-chrome layout no longer plays two transitions with a blank page between them. `back()` now republishes an unchanged screen with its current response revision, so NativePHP drops the frame instead of re-pushing the screen being left. This affects the toolbar back button and the edge swipe, in stack layouts and tab layouts. Android was not affected.
- iOS XCTest: rendered-accessibility tests for List Item context-menu actions and Switch semantics now enable system accessibility themselves, so they no longer see an empty accessibility tree on simulators where accessibility was never switched on. The Feedback Center hit-target snapshot pins dark appearance. Assertions and reference images are unchanged.

### Known limitations

- Correction to RC4: not all 62 iOS failures predated RC4. On the reference iPhone 17 Pro / iOS 26.5 simulator the suite had 4 failures, all environmental and now fixed; it passes with 0 failures. The other 59 are pixel-level runtime differences on iOS 27.0, where snapshot references had not been recorded. The iOS 27 set under Changed resolves them.
- Tabs snapshot references do not capture the selected-segment indicator on iOS 26.5. The iOS 27 references do.
- The iOS 27 Media crop-sheet reference does not show the "Crop" navigation title, which the iOS 26.5 reference draws in white. A host-app capture on iOS 27 has not yet confirmed whether the title is legible on device.

## 1.0.0-RC4 - 2026-10-24

### Added

- List Item `context-menu`: a native long-press menu (SwiftUI `.contextMenu` on iOS, Material 3 `DropdownMenu` on Android) with labelled items, shared/platform icons, destructive role, disabled items, and PHP callbacks. Enabled items are also VoiceOver and TalkBack actions, so no long press is required.
- Form-level validation errors on the existing Callout: `error-for="key"` shows that `ValidatesFields` key's first message, and `error-summary` lists every key's first message under a translatable heading (`firstlight::validation.summary`). Both default to `danger` and render nothing while there is nothing to show. No new catalogue tag.
- Screen-reader announcements for validation errors. After a failed press or keyboard submit, VoiceOver and TalkBack speak a summary of all messages once and screen-reader focus moves to the first invalid field; a failed field update (blur, live, change, `updated{Property}`) speaks only its own message without moving focus. iOS moves VoiceOver focus without opening the keyboard; Android moves input focus only to Text Field, Text Area, and Code Editor, and only while TalkBack is on.
- `FirstlightUI\Testing\ScreenAssertions::register()` adds Firstlight checks to NativePHP's `Native::test()` harness: `assertFieldError()`, `assertNoFieldError()`, `assertHasErrors()`, `assertHasNoErrors()`, `field()`, `choose()` by stable value, `listItem()`, `assertListItem()`, `assertMissingListItem()`, `assertListItemCount()`, `pressListItem()` including swipe actions, Confirmation Dialog `assertConfirmationDialog()`, `confirmDialog()` and `cancelDialog()`, `assertFeedbackSent()` and `assertNoFeedbackSent()`. It also adds the Pest expectations `toHaveFieldError()` and `toHaveListItem()`.
- `php artisan make:firstlight-screen` creates a `FirstlightUI\NativeComponent` screen and its Blade view. `--form`, `--list` and `--destroy` add `submit()`, list pagination and confirmed deletion. `--test` adds a Pest test.
- `NativeComponent::isRootScreen()` reports whether anything is below the screen on PHP's navigation stack, so a native-chrome layout can show a large title on the first screen and a back button on pushed ones.
- App recipes for a list and detail flow, a searchable list, a form screen, and a settings screen. Each runs unchanged in the showcase app with tests.

### Changed

- `submit()` now keeps the messages of a `ValidationException` thrown by its action (for example `ValidationException::withMessages(['form' => ...])`), so actions can fail the whole form. Previously those messages were discarded.
- The package now requires `illuminate/console` to register the generator.

### Fixed

- iOS: pressing a Button while a Text Field, Text Area, Code Editor or Search Field is focused now publishes the field's pending `.blur` or `.debounce` change before the press, so the handler reads the typed value instead of the previous one. The fields now register with NativePHP's keyboard focus policy, as Mobile UI's own inputs do. Android is unchanged until NativePHP ships the equivalent hook.

### Known limitations

- TalkBack focus on the first invalid field was observed on the Android emulator. VoiceOver cannot run in the iOS Simulator, and spoken output was not captured on either platform; those parts are covered by PHP, XCTest and Robolectric tests. Physical-device VoiceOver and TalkBack checks remain outstanding.
- The error summary lists messages in rule order, not screen order; declare rules in the order fields appear.
- Android does not yet publish a focused field's pending `.blur` or `.debounce` change before a Button press; that needs the hook from NativePHP/mobile-air#565, which is merged but not released. Use plain `native:model` or `.live` for Button-submitted forms that must work on both platforms. On iOS, Icon Button and List Item presses also do not flush the focused field.
- The app recipes were verified on an iOS 27 simulator and an API 37 Android emulator, not on physical devices, in dark mode, or with VoiceOver or TalkBack.
- The RC3 qualification limits still apply: physical-device, spoken VoiceOver/TalkBack traversal, soak/performance and wider-application qualification remain outstanding.

## 1.0.0-RC3 - 2026-10-23

### Fixed

- Android Media now opens the system photo picker, camera and document picker, copies the pick to the cache directory and emits its real path. It previously emitted fixed placeholder paths that the PHP side could not store.
- Media crop Confirm now stores the region the crop sheet shows (centred at the locked or image aspect, narrowed by zoom) on iOS and Android, instead of the uncropped original.
- The plugin manifest declares a default iOS `NSCameraUsageDescription`, so Media's Camera option no longer terminates apps on physical iPhones that omit one. Application `permissions` entries still override it.
- Document the installable Composer constraint (`^1.0@RC`) and describe the package as a release candidate.
- Android Callout tone icons are no longer clipped. The icon matches the message's first line height and scales with font size, as on iOS. It is now hidden from TalkBack, as the contract requires.

### Changed

- Bottom Sheets open at the height of their content on iOS and Android instead of a fixed half-height stop. Short sheets stay short and tall sheets open fully, so controls at the bottom are visible without dragging; the height follows content and text-size changes, up to a full-height sheet. Both platforms now use Firstlight renderers instead of Mobile UI's `bottom_sheet` renderers. The public API is unchanged and `detents` is still rejected.

### Known limitations

- The iOS Bottom Sheet renderer and its XCTest cases were written without an iOS build: neither has been compiled nor run on a simulator or device. Content-height presentation, the full-height cap for very tall content, and the first-presentation transition still need simulator verification.
- Android Bottom Sheet content taller than the screen is clipped rather than scrolled. The Callout and Bottom Sheet fixes have no emulator or device evidence yet, and the Bottom Sheet documentation screenshots predate the content-height change.
- The RC2 qualification limits still apply: physical-device, spoken VoiceOver/TalkBack traversal, soak/performance and wider-application qualification remain outstanding, and the upstream theme-ownership race remains deferred.
- Requirements remain PHP `^8.4`, NativePHP Mobile `^4.6`, Mobile UI `^0.8`, iOS 18+, Android API 29+, and Swift tools 6.2.

## 1.0.0-RC2 - 2026-10-23

### Added

- Optional decorative Status Label icons using the shared `icon`, `icon-ios`, and `icon-android` contract, with tone-owned foregrounds in both appearances.
- Static Metric display with a label, formatted string value, optional detail and semantic tone, one accessible description, tabular figures and large-text wrapping.
- Catalogue decision notes for the core-owned accessible tappable surface and a design-only status-history display.

### Fixed

- Deliver Feedback action and dismissal events to the active screen's `#[On]` handlers as well as Laravel listeners, preserving exactly-once consumption and action-before-dismiss ordering. Screen-local Undo now participates in the normal interaction repaint.

### Known limitations

- Physical-device, spoken VoiceOver/TalkBack traversal, soak/performance and wider-application qualification remain outstanding; simulator/emulator evidence is not stable-release qualification.
- Arbitrary tappable surfaces remain a NativePHP core accessibility handoff; Metric is display-only, and no status-history control is implemented.
- NativePHP's Android Material icon helper draws the resolved icon name but does not accept a separate variant-font argument.
- Opposite-system appearance previews in the showcase can lose contrast when upstream worker bootstraps overwrite the shared native theme. This existing theme-ownership race is explicitly deferred, not patched in Firstlight.
- Requirements remain PHP `^8.4`, NativePHP Mobile `^4.6`, Mobile UI `^0.8`, iOS 18+, Android API 29+, and Swift tools 6.2.

## 1.0.0-RC1 - 2026-10-21

### Added

- Theme-backed List Item leading/trailing icon tones and explicit hex icon colours on iOS and Android.
- `Feedback::fake()` with sent-record queries and assertions, including action keys.

### Fixed

- Document List pagination with NativePHP's supported `@endReached` event spelling.
- Share warning/on-warning theme tokens and accessible amber fallbacks across Status Label, Badge, Callout, and Feedback, including Android Badge's dark appearance.
- Apply the resolved field name and hint to iOS Text Field's editable and secure inputs.
- Treat null or empty List Item supporting/trailing text as absent.
- Keep wrapped iOS Status Label text inside its contrasting fill at maximum Dynamic Type while preserving compact single-line pills.
- Pin iOS snapshot appearance and fit Media, Pill Group, and Callout fixtures to their test canvases without relaxing snapshot equality.
- Preserve stderr diagnostics when a focused release-gate test floods stdout, without increasing the output or timeout limits.
- Align release-gate expectations with the existing Media catalogue and Feedback publication-generation contract; shorten component guidance without weakening its checks.

### Known limitations

- This release candidate is not stable-release qualification: physical-device, VoiceOver/TalkBack traversal, soak/performance, and wider-application evidence remain outstanding.
- Requirements: PHP `^8.4`, NativePHP Mobile `^4.6`, Mobile UI `^0.8`, iOS 18+, Android API 29+, and Swift tools 6.2.
- Blur-bound inputs do not guarantee publication before a separate button press; use live binding for button-submitted forms.
- Packagist `dev-main` was stale during investigation; a package maintainer must inspect its auto-update/app settings outside this repository.

## 0.1.0-alpha.1 - 2026-08-03

### Added

- Initial Firstlight UI package skeleton.
- Paired iOS and Android Segmented renderers using native platform controls.
- String, integer, null, disabled-option, validation, field metadata, and accessibility contracts for Segmented.
- Dynamic Type, Android font scaling, dark-mode, contrast, and representative snapshot coverage.
- Server-authoritative selection timing with repeated-attempt support.
- A separate showcase application for installation and real-device verification.

### Fixed

- Swift 6 actor isolation for the native iOS event transport.
