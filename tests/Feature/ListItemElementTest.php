<?php

use FirstlightUI\Elements\ListItem;
use FirstlightUI\FirstlightTagPrecompiler;
use Native\Mobile\Edge\CallbackRegistry;
use Native\Mobile\Edge\ElementRegistry;
use Native\Mobile\Edge\NativeElementCollector;
use Native\Mobile\Edge\NativeTagPrecompiler;
use Native\Mobile\Icon\AndroidSymbol;
use Native\Mobile\Icon\IosSymbol;
use Native\Mobile\Platform;

enum ListItemTestIosIcon: string implements IosSymbol
{
    case Account = 'person.crop.circle';
    case Forward = 'chevron.right';
}

enum ListItemTestAndroidIcon: string implements AndroidSymbol
{
    case Account = 'account_circle';
    case Forward = 'chevron_right';

    public function variant(): string
    {
        return 'outlined';
    }
}

beforeEach(function () {
    NativeElementCollector::reset();
    ElementRegistry::reset();
    Platform::set(null);
    ElementRegistry::register('firstlight.list-item', ListItem::class);
});

afterEach(function () {
    NativeTagPrecompiler::setActive(false);
    NativeElementCollector::reset();
    ElementRegistry::reset();
    Platform::set(null);
});

function collectListItem(array $attributes, ?CallbackRegistry $registry = null): array
{
    NativeElementCollector::leaf('firstlight.list-item', $attributes);

    return NativeElementCollector::collect()->toArray($registry ?? new CallbackRegistry);
}

it('publishes meaningful leading labels, status and pending removal without disabling actions', function () {
    $tree = collectListItem([
        'headline' => 'Alex Morgan', 'leading-label' => '4B-12',
        'trailing-status' => 'Waiting to sync', 'trailing-status-tone' => 'warning',
        'state' => 'pending-removal', 'state-label' => 'Discharge waiting to sync',
        '_press' => 'openPatient(42)',
    ]);

    expect($tree['props'])->toMatchArray([
        'leading_type' => 'label', 'leading_value' => '4B-12',
        'trailing_type' => 'status', 'trailing_value' => 'Waiting to sync',
        'trailing_status_tone' => 'warning', 'state' => 'pending-removal',
        'state_label' => 'Discharge waiting to sync', 'disabled' => false,
    ])->and($tree['on_press'])->toBeGreaterThan(0);
});

it('publishes no press for a disabled row, which Mobile would otherwise run', function () {
    $tree = collectListItem(['headline' => 'Managed account', 'disabled' => true, '_press' => 'openAccount']);

    expect($tree['props']['disabled'])->toBeTrue()
        ->and($tree)->not->toHaveKey('on_press');
});

it('publishes navigates beside trailing metadata and omits it when false', function () {
    $navigating = collectListItem([
        'headline' => 'Digest', 'trailing-text' => 'Weekly', 'navigates' => true, '_press' => 'openDigest',
    ]);
    $plain = ListItem::make('Digest')->navigates()->navigates(false)->onPress('openDigest')->toArray(new CallbackRegistry);

    expect($navigating['props'])->toMatchArray([
        'navigates' => true, 'trailing_type' => 'text', 'trailing_value' => 'Weekly',
    ])->and($plain['props'])->not->toHaveKey('navigates');
});

it('rejects navigates with a trailing icon or a non-boolean value', function (array $attributes, string $message) {
    expect(fn () => collectListItem(['headline' => 'Account', '_press' => 'openAccount', ...$attributes]))
        ->toThrow(InvalidArgumentException::class, $message);
})->with([
    [['navigates' => true, 'trailing-icon' => 'chevron-right'], 'remove `trailing-icon`'],
    [['navigates' => 'yes'], '`navigates` must be a boolean'],
]);

it('requires spoken meaning for a nonnormal row state', function () {
    collectListItem(['headline' => 'Patient', 'state' => 'provisional', '_press' => 'openPatient']);
})->throws(InvalidArgumentException::class, 'state-label');

it('rejects ambiguous leading labels and trailing status', function (array $attributes) {
    collectListItem(['headline' => 'Patient', '_press' => 'openPatient', ...$attributes]);
})->with([
    [['leading-label' => '4B-12', 'leading-monogram' => 'AB']],
    [['trailing-status' => 'Syncing', 'trailing-text' => 'Today']],
    [['trailing-status' => 'Syncing', 'trailing-icon' => 'check']],
])->throws(InvalidArgumentException::class, 'exactly one');

it('publishes the complete application row contract', function () {
    $registry = new CallbackRegistry;
    $tree = collectListItem([
        'headline' => 'Account',
        'supporting' => 'Manage your profile and security',
        'leading-monogram' => 'WJ',
        'trailing-text' => 'Open',
        'disabled' => true,
        'a11y-label' => 'Account settings',
        'a11y-hint' => 'Opens account settings',
        '_press' => 'openAccount',
        'margin' => 8,
    ], $registry);

    expect($tree['type'])->toBe('firstlight.list-item')
        ->and($tree['props'])->toBe([
            'a11y_label' => 'Account settings',
            'a11y_hint' => 'Opens account settings',
            'disabled' => true,
            'headline' => 'Account',
            'supporting' => 'Manage your profile and security',
            'leading_type' => 'monogram',
            'leading_value' => 'WJ',
            'trailing_type' => 'text',
            'trailing_value' => 'Open',
        ])
        ->and($tree['layout']['margin'])->toBe(8.0)
        ->and($tree['style'] ?? [])->toBe([])
        ->and($tree)->not->toHaveKey('on_press');
});

it('publishes stable defaults for a headline-only row', function () {
    expect(collectListItem([
        'headline' => 'Account',
        '_press' => 'openAccount',
    ])['props'])->toBe([
        'disabled' => false,
        'headline' => 'Account',
    ]);
});

it('only publishes a swipe hint when explicitly enabled', function () {
    $row = ['headline' => 'Message', '_press' => 'openMessage'];
    expect(collectListItem($row)['props'])->not->toHaveKey('swipe_hint')
        ->and(collectListItem($row + ['swipe-hint' => true])['props']['swipe_hint'])->toBeTrue()
        ->and(collectListItem($row + ['swipeHint' => true])['props']['swipe_hint'])->toBeTrue()
        ->and(ListItem::make('Message')->onPress('openMessage')->swipeHint()->swipeHint(false)
            ->toArray(new CallbackRegistry)['props'])->not->toHaveKey('swipe_hint');
    expect(fn () => collectListItem($row + ['swipe-hint' => 'false']))
        ->toThrow(InvalidArgumentException::class, '`swipe-hint` must be a boolean');
});

it('publishes independently registered swipe actions without activating upstream dismissal', function () {
    Platform::set(Platform::ANDROID);
    $registry = new CallbackRegistry;
    $tree = collectListItem([
        'headline' => 'Message',
        '_press' => 'openMessage(42)',
        'leading-actions' => [
            ['method' => 'archive(42)', 'label' => 'Archive', 'icon' => 'archive'],
        ],
        'trailingActions' => [
            ['method' => 'requestDestroy(42)', 'label' => 'Delete', 'role' => 'destructive',
                'icon' => 'person', 'ios' => ListItemTestIosIcon::Account, 'android' => ListItemTestAndroidIcon::Account],
            ['method' => 'flag(73)', 'label' => 'Flag'],
        ],
    ], $registry);

    $leading = json_decode($tree['props']['firstlight_leading_actions_json'], true, flags: JSON_THROW_ON_ERROR);
    $trailing = json_decode($tree['props']['firstlight_trailing_actions_json'], true, flags: JSON_THROW_ON_ERROR);

    expect($tree['props'])->not->toHaveKeys(['leading_actions_json', 'trailing_actions_json', 'on_swipe_delete'])
        ->and(array_column($trailing, 'label'))->toBe(['Delete', 'Flag'])
        ->and($trailing[0])->toMatchArray(['icon' => 'account_circle', 'icon_variant' => 'outlined', 'role' => 'destructive'])
        ->and($registry->resolve($leading[0]['cb']))->toBe(['method' => 'archive', 'args' => [42]])
        ->and($registry->resolve($trailing[0]['cb']))->toBe(['method' => 'requestDestroy', 'args' => [42]])
        ->and($registry->resolve($trailing[1]['cb']))->toBe(['method' => 'flag', 'args' => [73]])
        ->and($registry->resolve($tree['on_press']))->toBe(['method' => 'openMessage', 'args' => [42]]);
});

it('accepts fluent swipe actions and empty edges', function () {
    $registry = new CallbackRegistry;
    $tree = ListItem::make('Message')->onPress('openMessage')
        ->leadingActions([])
        ->trailingActions([['method' => 'archive(19)', 'label' => 'Archive', 'fullSwipe' => true]])
        ->toArray($registry);

    expect($tree['props'])->not->toHaveKey('firstlight_leading_actions_json')
        ->and(json_decode($tree['props']['firstlight_trailing_actions_json'], true)[0])->toMatchArray([
            'label' => 'Archive', 'icon' => '', 'icon_variant' => '', 'role' => '', 'full_swipe' => true,
        ]);
});

it('rejects malformed or inaccessible swipe actions', function (mixed $actions) {
    collectListItem(['headline' => 'Message', '_press' => 'openMessage', 'trailing-actions' => $actions]);
})->with([
    'not an array' => ['delete'],
    'not a descriptor' => [['delete']],
    'missing method' => [[['label' => 'Delete']]],
    'blank method' => [[['method' => ' ', 'label' => 'Delete']]],
    'missing label' => [[['method' => 'delete']]],
    'blank label' => [[['method' => 'delete', 'label' => ' ']]],
    'unknown role' => [[['method' => 'delete', 'label' => 'Delete', 'role' => 'cancel']]],
    'truthy full swipe' => [[['method' => 'delete', 'label' => 'Delete', 'fullSwipe' => 'false']]],
    'secondary full swipe' => [[['method' => 'edit', 'label' => 'Edit'], ['method' => 'delete', 'label' => 'Delete', 'fullSwipe' => true]]],
    'invalid icon' => [[['method' => 'delete', 'label' => 'Delete', 'icon' => 42]]],
    'override without fallback' => [[['method' => 'delete', 'label' => 'Delete', 'ios' => 'trash']]],
    'unsupported action field' => [[['method' => 'delete', 'label' => 'Delete', 'disabled' => true]]],
])->throws(InvalidArgumentException::class);

it('publishes a context menu with roles, disabled items, and resolved icons', function () {
    Platform::set(Platform::IOS);
    $registry = new CallbackRegistry;
    $tree = collectListItem([
        'headline' => 'Message',
        '_press' => 'openMessage(42)',
        'context-menu' => [
            ['method' => 'reply(42)', 'label' => 'Reply', 'icon' => 'person',
                'ios' => ListItemTestIosIcon::Account, 'android' => ListItemTestAndroidIcon::Account],
            ['method' => 'forward(42)', 'label' => 'Forward', 'disabled' => true],
            ['method' => 'requestDestroy(42)', 'label' => 'Delete', 'role' => 'destructive', 'disabled' => false],
        ],
    ], $registry);

    $menu = json_decode($tree['props']['firstlight_context_menu_json'], true, flags: JSON_THROW_ON_ERROR);

    expect(array_column($menu, 'label'))->toBe(['Reply', 'Forward', 'Delete'])
        ->and($menu[0])->toMatchArray(['icon' => 'person.crop.circle', 'role' => '', 'disabled' => false])
        ->and($menu[1])->toMatchArray(['cb' => 0, 'icon' => '', 'role' => '', 'disabled' => true])
        ->and($menu[2])->toMatchArray(['role' => 'destructive', 'disabled' => false])
        ->and($registry->resolve($menu[0]['cb']))->toBe(['method' => 'reply', 'args' => [42]])
        ->and($registry->resolve($menu[2]['cb']))->toBe(['method' => 'requestDestroy', 'args' => [42]])
        ->and($tree['props'])->not->toHaveKeys(['trailing_menu', 'on_long_press'])
        ->and($tree)->not->toHaveKey('on_long_press');
});

it('accepts the camel case alias, fluent context menus, and an empty menu', function () {
    Platform::set(Platform::ANDROID);
    $alias = collectListItem([
        'headline' => 'Message',
        '_press' => 'openMessage',
        'contextMenu' => [['method' => 'pin', 'label' => 'Pin', 'icon' => 'person', 'android' => ListItemTestAndroidIcon::Account]],
    ]);
    $fluent = ListItem::make('Message')->onPress('openMessage')
        ->contextMenu([['method' => 'pin', 'label' => 'Pin']])
        ->toArray(new CallbackRegistry);
    $empty = ListItem::make('Message')->onPress('openMessage')->contextMenu([])->toArray(new CallbackRegistry);

    expect(json_decode($alias['props']['firstlight_context_menu_json'], true)[0])
        ->toMatchArray(['label' => 'Pin', 'icon' => 'account_circle', 'icon_variant' => 'outlined'])
        ->and(json_decode($fluent['props']['firstlight_context_menu_json'], true)[0])
        ->toMatchArray(['label' => 'Pin', 'icon' => '', 'icon_variant' => '', 'role' => '', 'disabled' => false])
        ->and($empty['props'])->not->toHaveKey('firstlight_context_menu_json');
});

it('rejects malformed or inaccessible context menu items', function (mixed $items) {
    collectListItem(['headline' => 'Message', '_press' => 'openMessage', 'context-menu' => $items]);
})->with([
    'not an array' => ['reply'],
    'not a descriptor' => [['reply']],
    'missing method' => [[['label' => 'Reply']]],
    'blank method' => [[['method' => ' ', 'label' => 'Reply']]],
    'missing label' => [[['method' => 'reply']]],
    'blank label' => [[['method' => 'reply', 'label' => ' ']]],
    'unknown role' => [[['method' => 'reply', 'label' => 'Reply', 'role' => 'cancel']]],
    'non-boolean disabled' => [[['method' => 'reply', 'label' => 'Reply', 'disabled' => 'yes']]],
    'invalid icon' => [[['method' => 'reply', 'label' => 'Reply', 'icon' => 42]]],
    'override without fallback' => [[['method' => 'reply', 'label' => 'Reply', 'ios' => 'arrowshape.turn.up.left']]],
    'nested submenu' => [[['method' => 'reply', 'label' => 'Reply', 'items' => []]]],
])->throws(InvalidArgumentException::class);

it('accepts each leading identity and exactly one trailing affordance', function (array $attributes, array $expected) {
    expect(collectListItem([
        'headline' => 'Account',
        '_press' => 'openAccount',
        ...$attributes,
    ])['props'])->toMatchArray($expected);
})->with([
    'avatar' => [
        ['leading-avatar' => 'https://example.test/avatar.png'],
        ['leading_type' => 'avatar', 'leading_value' => 'https://example.test/avatar.png'],
    ],
    'monogram' => [
        ['leading-monogram' => 'Å'],
        ['leading_type' => 'monogram', 'leading_value' => 'Å'],
    ],
    'leading icon' => [
        ['leading-icon' => 'person'],
        ['leading_type' => 'icon', 'leading_value' => 'person'],
    ],
    'trailing icon' => [
        ['trailing-icon' => 'chevron-right'],
        ['trailing_type' => 'icon', 'trailing_value' => 'chevron-right'],
    ],
    'trailing text' => [
        ['trailing-text' => 'Open'],
        ['trailing_type' => 'text', 'trailing_value' => 'Open'],
    ],
]);

it('resolves icon fallbacks overrides and Android variants through IconResolver', function () {
    $unknown = ListItem::make('Account')
        ->leadingIcon('person', ListItemTestIosIcon::Account, ListItemTestAndroidIcon::Account)
        ->trailingIcon('chevron-right', ListItemTestIosIcon::Forward, ListItemTestAndroidIcon::Forward)
        ->onPress('openAccount')
        ->toArray(new CallbackRegistry);

    Platform::set(Platform::IOS);
    $ios = ListItem::make('Account')
        ->leadingIcon('person', ListItemTestIosIcon::Account, ListItemTestAndroidIcon::Account)
        ->trailingIcon('chevron-right', ListItemTestIosIcon::Forward, ListItemTestAndroidIcon::Forward)
        ->onPress('openAccount')
        ->toArray(new CallbackRegistry);

    Platform::set(Platform::ANDROID);
    $android = ListItem::make('Account')
        ->leadingIcon('person', ListItemTestIosIcon::Account, ListItemTestAndroidIcon::Account)
        ->trailingIcon('chevron-right', ListItemTestIosIcon::Forward, ListItemTestAndroidIcon::Forward)
        ->onPress('openAccount')
        ->toArray(new CallbackRegistry);

    expect($unknown['props'])->toMatchArray([
        'leading_value' => 'person',
        'trailing_value' => 'chevron-right',
    ])->and($unknown['props'])->not->toHaveKeys([
        'leading_icon_variant',
        'trailing_icon_variant',
    ])->and($ios['props'])->toMatchArray([
        'leading_value' => 'person.crop.circle',
        'trailing_value' => 'chevron.right',
    ])->and($android['props'])->toMatchArray([
        'leading_value' => 'account_circle',
        'leading_icon_variant' => 'outlined',
        'trailing_value' => 'chevron_right',
        'trailing_icon_variant' => 'outlined',
    ]);
});

it('accepts kebab and camel case aliases for content and icon overrides', function () {
    Platform::set(Platform::IOS);

    $kebab = collectListItem([
        'headline' => 'Account',
        'leading-icon' => 'person',
        'leading-icon-ios' => 'person.crop.circle',
        'trailing-icon' => 'chevron-right',
        'trailing-icon-ios' => 'chevron.right',
        '_press' => 'openAccount',
    ]);
    $camel = collectListItem([
        'headline' => 'Account',
        'leadingIcon' => 'person',
        'leadingIconIos' => 'person.circle',
        'trailingIcon' => 'chevron-right',
        'trailingIconIos' => 'arrow.forward',
        '_press' => 'openAccount',
    ]);

    expect($kebab['props'])->toMatchArray([
        'leading_value' => 'person.crop.circle',
        'trailing_value' => 'chevron.right',
    ])->and($camel['props'])->toMatchArray([
        'leading_value' => 'person.circle',
        'trailing_value' => 'arrow.forward',
    ]);
});

it('requires a non-empty headline and press callback', function (array $attributes, string $message) {
    collectListItem($attributes);
})->with([
    'missing headline' => [['_press' => 'openAccount'], 'non-empty `headline`'],
    'blank headline' => [['headline' => " \n", '_press' => 'openAccount'], 'non-empty `headline`'],
    'missing press' => [['headline' => 'Account'], 'requires `@press`'],
])->throws(InvalidArgumentException::class);

it('requires strict text booleans icon types and non-empty optional content', function (array $attributes, string $message) {
    collectListItem([
        'headline' => 'Account',
        '_press' => 'openAccount',
        ...$attributes,
    ]);
})->with([
    'numeric headline' => [['headline' => 42], '`headline` must be a string'],
    'numeric supporting' => [['supporting' => 42], '`supporting` must be a string'],
    'string disabled' => [['disabled' => 'false'], '`disabled` must be a boolean'],
    'numeric a11y label' => [['a11y-label' => 42], '`a11y-label` must be a string'],
    'blank a11y label' => [['a11y-label' => '  '], 'non-empty `a11y-label`'],
    'numeric a11y hint' => [['a11y-hint' => 42], '`a11y-hint` must be a string'],
    'blank a11y hint' => [['a11y-hint' => " \n"], 'non-empty `a11y-hint`'],
    'blank avatar' => [['leading-avatar' => ''], 'non-empty `leading-avatar`'],
    'long monogram' => [['leading-monogram' => 'ABC'], 'one or two characters'],
    'numeric monogram' => [['leading-monogram' => 42], '`leading-monogram` must be a string'],
    'numeric leading icon' => [['leading-icon' => 42], '`leading-icon` must be a string'],
    'invalid iOS leading icon' => [['leading-icon' => 'person', 'leading-icon-ios' => 42], '`leading-icon-ios` must be an IosSymbol or string'],
    'invalid Android trailing icon' => [['trailing-icon' => 'forward', 'trailing-icon-android' => []], '`trailing-icon-android` must be an AndroidSymbol or string'],
    'leading override without fallback' => [['leading-icon-ios' => 'person.circle'], '`leading-icon` shared fallback'],
    'trailing override without fallback' => [['trailing-icon-android' => 'chevron_right'], '`trailing-icon` shared fallback'],
])->throws(InvalidArgumentException::class);

it('rejects ambiguous leading and trailing content', function (array $attributes, string $message) {
    collectListItem([
        'headline' => 'Account',
        '_press' => 'openAccount',
        ...$attributes,
    ]);
})->with([
    'two leading identities' => [[
        'leading-avatar' => 'avatar.png',
        'leading-monogram' => 'AJ',
    ], 'exactly one leading'],
    'icon and identity' => [[
        'leading-icon' => 'person',
        'leading-avatar' => 'avatar.png',
    ], 'exactly one leading'],
    'two trailing affordances' => [[
        'trailing-icon' => 'chevron-right',
        'trailing-text' => 'Open',
    ], 'exactly one trailing'],
])->throws(InvalidArgumentException::class);

it('publishes icon tones and explicit colours with both attribute spellings', function () {
    $tree = collectListItem([
        'headline' => 'Issue', '_press' => 'openIssue',
        'leading-icon' => 'error', 'leading-icon-tone' => 'danger', 'leading-icon-color' => '#123ABC',
        'trailingIcon' => 'warning', 'trailingIconTone' => 'warning', 'trailingIconColor' => '#456',
    ]);

    expect($tree['props'])->toMatchArray([
        'leading_icon_tone' => 'danger', 'leading_icon_color' => '#123ABC',
        'trailing_icon_tone' => 'warning', 'trailing_icon_color' => '#456',
        'warning_color' => '#B45309', 'dark_warning_color' => '#FBBF24',
    ]);
});

it('clears optional text without clearing a trailing icon', function () {
    $item = ListItem::make('Issue')->onPress('openIssue')->supporting('Old')->trailingText('Old');
    $item->supporting(null)->trailingText('');
    expect($item->toArray(new CallbackRegistry)['props'])->not->toHaveKeys(['supporting', 'trailing_type', 'trailing_value']);

    $item->trailingText('New');
    $item->applyAttributes(['trailingText' => null]);
    expect($item->toArray(new CallbackRegistry)['props'])->not->toHaveKeys(['trailing_type', 'trailing_value']);

    $item->trailingIcon('forward')->trailingText(null);
    $item->applyAttributes(['trailing-text' => '', 'supporting' => null]);
    expect($item->toArray(new CallbackRegistry)['props'])->toMatchArray(['trailing_type' => 'icon', 'trailing_value' => 'forward']);
});

it('rejects invalid icon tones and colours', function (array $attributes) {
    collectListItem(['headline' => 'Issue', '_press' => 'openIssue', ...$attributes]);
})->with([
    [['leading-icon-tone' => 'brand']],
    [['trailingIconTone' => 42]],
    [['leading-icon-color' => 'red']],
    [['trailingIconColor' => '#12345']],
])->throws(InvalidArgumentException::class);

it('rejects APIs outside the narrow application row contract', function (string $attribute, mixed $value) {
    collectListItem([
        'headline' => 'Account',
        '_press' => 'openAccount',
        $attribute => $value,
    ]);
})->with([
    ['overline', 'Settings'],
    ['leading-image', 'cover.png'],
    ['leading-checkbox', true],
    ['leading-radio', true],
    ['trailing-checkbox', true],
    ['trailing-switch', true],
    ['trailing-icon-button', 'ellipsis'],
    ['trailing-a11y-label', 'More actions'],
    ['trailing-menu', []],
    ['trailing-badges', []],
    ['on-swipe-delete', 'delete'],
    ['on-leading-change', 'changed'],
    ['on-trailing-change', 'changed'],
    ['_trailingPress', 'more'],
    ['_longPress', 'preview'],
    ['_doubleTap', 'openTwice'],
    ['_navigate', ['route' => '/account']],
    ['value', 'account'],
    ['selected', true],
    ['loading', true],
    ['sync-mode', 'live'],
    ['_change', 'changed'],
    ['helper', 'Choose an account'],
    ['error', 'Unavailable'],
    ['required', true],
    ['headline-color', '#FF0000'],
    ['container-color', '#FFFFFF'],
    ['tonal-elevation', 2],
    ['shadow-elevation', 2],
    ['font', 'Inter-Bold'],
])->throws(InvalidArgumentException::class, 'does not support');

it('precompiles only the self-closing public tag through the NativePHP Blade seam', function () {
    NativeTagPrecompiler::setActive(true);

    $compiled = (new FirstlightTagPrecompiler)(
        '<firstlight:list-item headline="Account" trailing-icon="chevron-right" @press="openAccount" />'
    );
    $paired = (new FirstlightTagPrecompiler)(
        '<firstlight:list-item headline="Account" @press="openAccount">Content</firstlight:list-item>'
    );

    expect($compiled)
        ->toContain('<x-native-firstlight-list-item')
        ->toContain('headline="Account"')
        ->toContain('trailing-icon="chevron-right"')
        ->toContain('_press="openAccount"')
        ->not->toContain('<firstlight:list-item')
        ->and($paired)->toBe(
            '<firstlight:list-item headline="Account" @press="openAccount">Content</firstlight:list-item>'
        );
});

it('declares paired renderer identifiers without an adapter mapping', function () {
    $manifest = json_decode(file_get_contents(dirname(__DIR__, 2).'/nativephp.json'), true, flags: JSON_THROW_ON_ERROR);

    expect($manifest['components'])->toContain([
        'type' => 'firstlight.list-item',
        'element' => 'FirstlightUI\\Elements\\ListItem',
        'blade' => 'FirstlightUI\\Components\\ListItem',
        'android_renderer' => 'dev.firstlightui.plugins.firstlight_ui.ui.FirstlightListItemRenderer',
        'ios_renderer' => 'ListItemRenderer',
        'self_closing' => true,
    ]);
});
