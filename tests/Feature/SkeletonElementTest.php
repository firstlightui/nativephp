<?php

use FirstlightUI\Elements\Skeleton;
use Native\Mobile\Edge\CallbackRegistry;

it('publishes one named pulsing text placeholder by default', function () {
    $tree = Skeleton::make()->a11yLabel('Loading notes')->toArray(new CallbackRegistry);

    expect($tree['type'])->toBe('firstlight.skeleton')
        ->and($tree['props'])->toBe(['a11y_label' => 'Loading notes', 'lines' => 3, 'animated' => true]);
});

it('accepts layout classes before or after the accessibility label', function () {
    foreach ([
        Skeleton::make()->class('w-full')->a11yLabel('Loading'),
        Skeleton::make()->a11yLabel('Loading')->class('w-full'),
    ] as $element) {
        $tree = $element->toArray(new CallbackRegistry);
        expect($tree['layout']['width'])->toBe('fill')->and($tree['props']['a11y_label'])->toBe('Loading');
    }
});

it('accepts a static single line from Blade and six lines from PHP', function () {
    $element = Skeleton::make();
    $element->applyAttributes(['a11y-label' => 'Loading title', 'lines' => '1', 'animated' => false]);
    expect($element->toArray(new CallbackRegistry)['props'])
        ->toBe(['a11y_label' => 'Loading title', 'lines' => 1, 'animated' => false])
        ->and($element->lines(6)->toArray(new CallbackRegistry)['props']['lines'])->toBe(6);
});

it('rejects unnamed, malformed or interactive placeholders', function (array $attrs) {
    $element = Skeleton::make();
    $element->applyAttributes($attrs + ['a11y-label' => 'Loading']);
    $element->toArray(new CallbackRegistry);
})->with([
    [['a11y-label' => ' ']], [['lines' => 0]], [['lines' => 7]], [['lines' => 2.5]],
    [['lines' => '3px']], [['animated' => 'nope']], [['_press' => 'open']],
    [['_doubleTap' => 'open']], [['_swipeDelete' => 'remove']], [['_navigate' => ['url' => '/notes']]],
    [['native:model' => 'notes']], [['_model' => 'notes']], [['sync-mode' => 'live']],
])->throws(InvalidArgumentException::class);

it('rejects inherited EDGE actions before publishing a skeleton', function (string $method, mixed $argument) {
    $registry = new CallbackRegistry;
    expect(fn () => Skeleton::make()->a11yLabel('Loading notes')->{$method}($argument)->toArray($registry))
        ->toThrow(InvalidArgumentException::class, 'display-only');
    expect($registry->expressions())->toBeEmpty()->and($registry->navigations())->toBeEmpty();
})->with([
    ['onPress', 'open'], ['onTap', 'open'], ['onLongPress', 'open'], ['onDoubleTap', 'open'],
    ['onPressDown', 'start'], ['onPressUp', 'stop'], ['onSwipeDelete', 'remove'],
    ['setNavigateConfig', ['url' => '/notes']],
]);

it('rejects callback IDs passed as generic props', function () {
    Skeleton::make()->a11yLabel('Loading')->setProp('on_double_tap', 42)->toArray(new CallbackRegistry);
})->throws(InvalidArgumentException::class, 'on_double_tap');

it('requires a label even when built directly', function () {
    Skeleton::make()->toArray(new CallbackRegistry);
})->throws(InvalidArgumentException::class, 'a11y-label');
