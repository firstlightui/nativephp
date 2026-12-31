<?php

it('declares the Firstlight package identity', function () {
    $composer = json_decode(file_get_contents(dirname(__DIR__, 2).'/composer.json'), true, flags: JSON_THROW_ON_ERROR);
    $manifest = json_decode(file_get_contents(dirname(__DIR__, 2).'/nativephp.json'), true, flags: JSON_THROW_ON_ERROR);

    expect($composer['name'])->toBe('firstlightui/nativephp')
        ->and($composer['type'])->toBe('nativephp-ui-plugin')
        ->and($composer['require']['php'])->toBe('^8.4')
        ->and($composer['require']['nativephp/mobile'])->toBe('^4.9')
        ->and($composer['require']['nativephp/mobile-ui'])->toBe('^0.11 || ^0.12')
        ->and($composer['require-dev']['pestphp/pest'])->toBe('^5.0')
        ->and($composer['autoload']['psr-4'])->toBe(['FirstlightUI\\' => 'src/'])
        ->and($manifest['name'])->toBe('firstlightui/nativephp')
        ->and($manifest['version'])->toBe('1.3.0')
        ->and($manifest['namespace'])->toBe('Firstlight')
        ->and($manifest['platforms'])->toBe(['android', 'ios'])
        ->and($manifest['android']['min_version'])->toBe(29)
        ->and($manifest['ios']['min_version'])->toBe('18.2');
});

it('registers the Feedback Center root host and only the haptics bridge functions', function () {
    $manifest = json_decode(file_get_contents(dirname(__DIR__, 2).'/nativephp.json'), true, flags: JSON_THROW_ON_ERROR);

    expect($manifest['ios']['init_function'])->toBe('registerFirstlightUI')
        ->and($manifest['android']['init_function'])->toBe('dev.firstlightui.plugins.firstlight_ui.registerFirstlightUI')
        ->and($manifest['android'])->not->toHaveKey('bridge_functions')
        ->and($manifest['ios'])->not->toHaveKey('bridge_functions')
        ->and(array_column($manifest['bridge_functions'], 'name'))->toBe(['Firstlight.Haptics.Play', 'Firstlight.Haptics.SetEnabled', 'Firstlight.Haptics.IsEnabled']);

    $sources = fn (string $glob): string => implode("\n", array_map('file_get_contents', glob(dirname(__DIR__, 2).$glob)));
    $ios = $sources('/resources/ios/*.swift');
    $android = $sources('/resources/android/*.kt');

    foreach ($manifest['bridge_functions'] as $function) {
        [$iosOwner, $iosClass] = explode('.', $function['ios']);
        $androidClass = substr($function['android'], strrpos($function['android'], '.') + 1);

        expect($ios)->toContain("enum {$iosOwner} {", "class {$iosClass}: BridgeFunction")
            ->and($android)->toContain('package '.substr($function['android'], 0, strrpos($function['android'], '.', -strlen($androidClass) - 2)), "class {$androidClass}(");
    }
});

it('declares the iOS camera usage description Media needs on a physical device', function () {
    $manifest = json_decode(file_get_contents(dirname(__DIR__, 2).'/nativephp.json'), true, flags: JSON_THROW_ON_ERROR);

    expect($manifest['ios']['info_plist']['NSCameraUsageDescription'] ?? '')->not->toBe('');
});

it('registers the production component catalogue with canonical renderers', function () {
    $manifest = json_decode(file_get_contents(dirname(__DIR__, 2).'/nativephp.json'), true, flags: JSON_THROW_ON_ERROR);

    expect($manifest['components'])->toBe([
        [
            'type' => 'firstlight.choice-group',
            'element' => 'FirstlightUI\\Elements\\ChoiceGroup',
            'blade' => 'FirstlightUI\\Components\\ChoiceGroup',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.ChoiceGroupRenderer',
            'ios_renderer' => 'ChoiceGroupRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.pill-group',
            'element' => 'FirstlightUI\\Elements\\PillGroup',
            'blade' => 'FirstlightUI\\Components\\PillGroup',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.PillGroupRenderer',
            'ios_renderer' => 'PillGroupRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.reorder-list',
            'element' => 'FirstlightUI\\Elements\\ReorderList',
            'blade' => 'FirstlightUI\\Components\\ReorderList',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.ReorderListRenderer',
            'ios_renderer' => 'ReorderListRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.segmented',
            'element' => 'FirstlightUI\\Elements\\Segmented',
            'blade' => 'FirstlightUI\\Components\\Segmented',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.SegmentedRenderer',
            'ios_renderer' => 'SegmentedRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.tabs',
            'element' => 'FirstlightUI\\Elements\\Tabs',
            'blade' => 'FirstlightUI\\Components\\Tabs',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.TabsRenderer',
            'ios_renderer' => 'TabsRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.status-label',
            'element' => 'FirstlightUI\\Elements\\StatusLabel',
            'blade' => 'FirstlightUI\\Components\\StatusLabel',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.StatusLabelRenderer',
            'ios_renderer' => 'StatusLabelRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.metric',
            'element' => 'FirstlightUI\\Elements\\Metric',
            'blade' => 'FirstlightUI\\Components\\Metric',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.MetricRenderer',
            'ios_renderer' => 'MetricRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.callout',
            'element' => 'FirstlightUI\\Elements\\Callout',
            'blade' => 'FirstlightUI\\Components\\Callout',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.CalloutRenderer',
            'ios_renderer' => 'CalloutRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.badge',
            'element' => 'FirstlightUI\\Elements\\Badge',
            'blade' => 'FirstlightUI\\Components\\Badge',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.FirstlightBadgeRenderer',
            'ios_renderer' => 'BadgeRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.button',
            'element' => 'FirstlightUI\\Elements\\Button',
            'blade' => 'FirstlightUI\\Components\\Button',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.FirstlightButtonRenderer',
            'ios_renderer' => 'FirstlightButtonRenderer',
            'self_closing' => true,
            'adapter' => [
                'package' => 'nativephp/mobile-ui',
                'type' => 'button',
            ],
        ],
        [
            'type' => 'firstlight.icon-button',
            'element' => 'FirstlightUI\\Elements\\IconButton',
            'blade' => 'FirstlightUI\\Components\\IconButton',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.IconButtonRenderer',
            'ios_renderer' => 'IconButtonRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.list-item',
            'element' => 'FirstlightUI\\Elements\\ListItem',
            'blade' => 'FirstlightUI\\Components\\ListItem',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.FirstlightListItemRenderer',
            'ios_renderer' => 'ListItemRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.list',
            'element' => 'FirstlightUI\\Elements\\ListContainer',
            'blade' => 'FirstlightUI\\Components\\ListContainer',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.FirstlightListRenderer',
            'ios_renderer' => 'FirstlightListRenderer',
            'self_closing' => false,
            'adapter' => [
                'package' => 'nativephp/mobile-ui',
                'type' => 'list',
            ],
        ],
        [
            'type' => 'firstlight.list-section',
            'element' => 'FirstlightUI\\Elements\\ListSection',
            'blade' => 'FirstlightUI\\Components\\ListSection',
            'android_renderer' => 'com.nativephp.plugins.native_ui.ui.EmptyRenderer',
            'ios_renderer' => 'NativeUIEmptyRenderer',
            'self_closing' => false,
            'adapter' => [
                'package' => 'nativephp/mobile-ui',
                'type' => 'list_section',
            ],
        ],
        [
            'type' => 'firstlight.progress',
            'element' => 'FirstlightUI\\Elements\\Progress',
            'blade' => 'FirstlightUI\\Components\\Progress',
            'android_renderer' => 'com.nativephp.plugins.native_ui.ui.ProgressBarRenderer',
            'ios_renderer' => 'NativeUIProgressBarRenderer',
            'self_closing' => true,
            'adapter' => [
                'package' => 'nativephp/mobile-ui',
                'type' => 'progress_bar',
            ],
        ],
        [
            'type' => 'firstlight.activity-indicator',
            'element' => 'FirstlightUI\\Elements\\ActivityIndicator',
            'blade' => 'FirstlightUI\\Components\\ActivityIndicator',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.FirstlightActivityIndicatorRenderer',
            'ios_renderer' => 'ActivityIndicatorRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.skeleton',
            'element' => 'FirstlightUI\\Elements\\Skeleton',
            'blade' => 'FirstlightUI\\Components\\Skeleton',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.SkeletonRenderer',
            'ios_renderer' => 'SkeletonRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.text-field',
            'element' => 'FirstlightUI\\Elements\\TextField',
            'blade' => 'FirstlightUI\\Components\\TextField',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.TextFieldRenderer',
            'ios_renderer' => 'TextFieldRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.search-field',
            'element' => 'FirstlightUI\\Elements\\SearchField',
            'blade' => 'FirstlightUI\\Components\\SearchField',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.SearchFieldRenderer',
            'ios_renderer' => 'SearchFieldRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.text-area',
            'element' => 'FirstlightUI\\Elements\\TextArea',
            'blade' => 'FirstlightUI\\Components\\TextArea',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.TextAreaRenderer',
            'ios_renderer' => 'TextAreaRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.code-editor',
            'element' => 'FirstlightUI\\Elements\\CodeEditor',
            'blade' => 'FirstlightUI\\Components\\CodeEditor',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.CodeEditorRenderer',
            'ios_renderer' => 'CodeEditorRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.media',
            'element' => 'FirstlightUI\\Elements\\Media',
            'blade' => 'FirstlightUI\\Components\\Media',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.MediaRenderer',
            'ios_renderer' => 'MediaRenderer',
            'self_closing' => true,
            'element_events' => ['clear'],
        ],
        [
            'type' => 'firstlight.chat',
            'element' => 'FirstlightUI\\Elements\\Chat',
            'blade' => 'FirstlightUI\\Components\\Chat',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.ChatRenderer',
            'ios_renderer' => 'ChatRenderer',
            'self_closing' => true,
            'element_events' => ['loadOlder', 'read', 'retry', 'action', 'openAttachment', 'windowChange'],
        ],
        [
            'type' => 'firstlight.chat-composer',
            'element' => 'FirstlightUI\\Elements\\ChatComposer',
            'blade' => 'FirstlightUI\\Components\\ChatComposer',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.ChatComposerRenderer',
            'ios_renderer' => 'ChatComposerRenderer',
            'self_closing' => true,
            'element_events' => ['send', 'attach', 'removeAttachment', 'typing'],
        ],
        [
            'type' => 'firstlight.date-picker',
            'element' => 'FirstlightUI\\Elements\\DatePicker',
            'blade' => 'FirstlightUI\\Components\\DatePicker',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.FirstlightDatePickerRenderer',
            'ios_renderer' => 'DatePickerRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.time-picker',
            'element' => 'FirstlightUI\\Elements\\TimePicker',
            'blade' => 'FirstlightUI\\Components\\TimePicker',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.TimePickerRenderer',
            'ios_renderer' => 'TimePickerRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.select',
            'element' => 'FirstlightUI\\Elements\\Select',
            'blade' => 'FirstlightUI\\Components\\Select',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.FirstlightSelectRenderer',
            'ios_renderer' => 'SelectRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.slider',
            'element' => 'FirstlightUI\\Elements\\Slider',
            'blade' => 'FirstlightUI\\Components\\Slider',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.FirstlightSliderRenderer',
            'ios_renderer' => 'SliderRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.stepper',
            'element' => 'FirstlightUI\\Elements\\Stepper',
            'blade' => 'FirstlightUI\\Components\\Stepper',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.StepperRenderer',
            'ios_renderer' => 'StepperRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.switch',
            'element' => 'FirstlightUI\\Elements\\SwitchControl',
            'blade' => 'FirstlightUI\\Components\\SwitchControl',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.SwitchRenderer',
            'ios_renderer' => 'SwitchRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.checkbox',
            'element' => 'FirstlightUI\\Elements\\Checkbox',
            'blade' => 'FirstlightUI\\Components\\Checkbox',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.FirstlightCheckboxRenderer',
            'ios_renderer' => 'CheckboxRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.alert-dialog',
            'element' => 'FirstlightUI\\Elements\\AlertDialog',
            'blade' => 'FirstlightUI\\Components\\AlertDialog',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.AlertDialogRenderer',
            'ios_renderer' => 'AlertDialogRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.confirmation-dialog',
            'element' => 'FirstlightUI\\Elements\\ConfirmationDialog',
            'blade' => 'FirstlightUI\\Components\\ConfirmationDialog',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.ConfirmationDialogRenderer',
            'ios_renderer' => 'ConfirmationDialogRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.modal',
            'element' => 'FirstlightUI\\Elements\\Modal',
            'blade' => 'FirstlightUI\\Components\\Modal',
            'android_renderer' => 'com.nativephp.plugins.native_ui.ui.ModalRenderer',
            'ios_renderer' => 'NativeUIModalRenderer',
            'self_closing' => false,
            'adapter' => [
                'package' => 'nativephp/mobile-ui',
                'type' => 'modal',
            ],
        ],
        [
            'type' => 'firstlight.bottom-sheet',
            'element' => 'FirstlightUI\\Elements\\BottomSheet',
            'blade' => 'FirstlightUI\\Components\\BottomSheet',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.FirstlightBottomSheetRenderer',
            'ios_renderer' => 'BottomSheetRenderer',
            'self_closing' => false,
        ],
        [
            'type' => 'firstlight.toolbar',
            'element' => 'FirstlightUI\\Elements\\Toolbar',
            'blade' => 'FirstlightUI\\Components\\Toolbar',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.ToolbarRenderer',
            'ios_renderer' => 'ToolbarRenderer',
            'self_closing' => false,
        ],
        [
            'type' => 'firstlight.toolbar-item',
            'element' => 'FirstlightUI\\Elements\\ToolbarItem',
            'blade' => 'FirstlightUI\\Components\\ToolbarItem',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.ToolbarItemRenderer',
            'ios_renderer' => 'ToolbarItemRenderer',
            'self_closing' => true,
        ],
        [
            'type' => 'firstlight.chip-bar',
            'element' => 'FirstlightUI\\Elements\\ChipBar',
            'blade' => 'FirstlightUI\\Components\\ChipBar',
            'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.ChipBarRenderer',
            'ios_renderer' => 'ChipBarRenderer',
            'self_closing' => false,
        ],
    ]);
});

it('registers Activity Indicator as paired Firstlight renderers rather than an adapter', function () {
    $manifest = json_decode(file_get_contents(dirname(__DIR__, 2).'/nativephp.json'), true, flags: JSON_THROW_ON_ERROR);
    $component = collect($manifest['components'])->firstWhere('type', 'firstlight.activity-indicator');

    expect($component)->not->toBeNull()
        ->and($component)->not->toHaveKey('adapter');
});

it('registers Checkbox as paired Firstlight renderers rather than an adapter', function () {
    $manifest = json_decode(file_get_contents(dirname(__DIR__, 2).'/nativephp.json'), true, flags: JSON_THROW_ON_ERROR);
    $component = collect($manifest['components'])->firstWhere('type', 'firstlight.checkbox');

    expect($component)->not->toBeNull()
        ->and($component)->not->toHaveKey('adapter');
});

it('registers List Item as paired Firstlight renderers rather than an adapter', function () {
    $manifest = json_decode(file_get_contents(dirname(__DIR__, 2).'/nativephp.json'), true, flags: JSON_THROW_ON_ERROR);
    $component = collect($manifest['components'])->firstWhere('type', 'firstlight.list-item');

    expect($component)->not->toBeNull()
        ->and($component)->not->toHaveKey('adapter');
});

it('registers Alert Dialog as paired Firstlight renderers rather than an adapter', function () {
    $manifest = json_decode(file_get_contents(dirname(__DIR__, 2).'/nativephp.json'), true, flags: JSON_THROW_ON_ERROR);
    $component = collect($manifest['components'])->firstWhere('type', 'firstlight.alert-dialog');

    expect($component)->not->toBeNull()
        ->and($component)->not->toHaveKey('adapter');
});

it('registers Confirmation Dialog as paired Firstlight renderers rather than an adapter', function () {
    $manifest = json_decode(file_get_contents(dirname(__DIR__, 2).'/nativephp.json'), true, flags: JSON_THROW_ON_ERROR);
    $component = collect($manifest['components'])->firstWhere('type', 'firstlight.confirmation-dialog');

    expect($component)->not->toBeNull()
        ->and($component)->not->toHaveKey('adapter');
});
