<?php

use FirstlightUI\Elements\Button;
use FirstlightUI\Elements\ChipBar;
use FirstlightUI\Elements\DatePicker;
use FirstlightUI\Elements\Select;
use FirstlightUI\FirstlightTagPrecompiler;
use Native\Mobile\Edge\CallbackRegistry;
use Native\Mobile\Edge\ElementRegistry;
use Native\Mobile\Edge\NativeElementCollector;
use Native\Mobile\Edge\NativeTagPrecompiler;

beforeEach(function () {
    NativeElementCollector::reset();
    ElementRegistry::reset();
    ElementRegistry::register('firstlight.chip-bar', ChipBar::class);
    ElementRegistry::register('firstlight.select', Select::class);
    ElementRegistry::register('firstlight.date-picker', DatePicker::class);
    ElementRegistry::register('firstlight.button', Button::class);
});

afterEach(function () {
    NativeTagPrecompiler::setActive(false);
    NativeElementCollector::reset();
    ElementRegistry::reset();
});

/** @param list<array{0: string, 1: array<string, mixed>}> $children */
function collectChipBar(array $attributes, array $children): array
{
    NativeElementCollector::open('firstlight.chip-bar', $attributes);
    foreach ($children as [$type, $childAttributes]) {
        NativeElementCollector::leaf($type, $childAttributes);
    }
    NativeElementCollector::close();

    return NativeElementCollector::collect()->toArray(new CallbackRegistry);
}

function billChips(): array
{
    return [
        ['firstlight.date-picker', ['label' => 'DOS', 'value' => '2026-12-15', 'display-text' => 'Today']],
        ['firstlight.select', ['label' => 'Provider', 'options' => ['shah' => 'Dr Priya Shah', 'pham' => 'Dr Anh Pham'], 'value' => 'shah']],
    ];
}

it('publishes its name and peek token, and presents every picker as a chip', function () {
    $tree = collectChipBar(['a11y-label' => 'Bill details', 'peek' => 'open-7'], billChips());

    expect($tree['type'])->toBe('firstlight.chip-bar')
        ->and($tree['props'])->toBe(['a11y_label' => 'Bill details', 'peek' => 'open-7'])
        ->and(array_column($tree['children'], 'type'))->toBe(['firstlight.date-picker', 'firstlight.select'])
        ->and(array_column(array_column($tree['children'], 'props'), 'variant'))->toBe(['chip', 'chip'])
        // Date Picker's chip-only caption is accepted because the bar made it a chip.
        ->and($tree['children'][0]['props']['display_text'])->toBe('Today');
});

it('publishes an integer token as a string and leaves the peek off without one', function (mixed $peek, ?string $expected) {
    $tree = collectChipBar(['a11y-label' => 'Bill details', 'peek' => $peek], billChips());

    expect($tree['props']['peek'] ?? null)->toBe($expected);
})->with([
    'integer' => [42, '42'],
    'null' => [null, null],
    'empty' => ['', null],
]);

it('rejects bars it cannot present', function (array $attributes, array $children, string $message) {
    expect(fn () => collectChipBar($attributes, $children))
        ->toThrow(InvalidArgumentException::class, $message);
})->with([
    'no name' => [[], billChips(), 'requires an `a11y-label`'],
    'blank name' => [['a11y-label' => '  '], billChips(), '`a11y-label` must be a non-empty string'],
    'no chips' => [['a11y-label' => 'Bill details'], [], 'at least one Select or Date Picker'],
    'other control' => [['a11y-label' => 'Bill details'], [['firstlight.button', ['label' => 'Bill', '_press' => 'bill']]], 'only Select and Date Picker'],
    'field select' => [['a11y-label' => 'Bill details'], [['firstlight.select', ['label' => 'Provider', 'options' => ['a' => 'A'], 'variant' => 'field']]], 'remove `variant="field"`'],
    'field date' => [['a11y-label' => 'Bill details'], [['firstlight.date-picker', ['label' => 'DOS', 'variant' => 'field']]], 'remove `variant="field"`'],
    'event' => [['a11y-label' => 'Bill details', '_press' => 'go'], billChips(), 'does not support `_press`'],
    'token type' => [['a11y-label' => 'Bill details', 'peek' => true], billChips(), '`peek` must be a string'],
]);

it('precompiles the paired bar and its chips through the NativePHP Blade seam', function () {
    NativeTagPrecompiler::setActive(true);

    $compiled = (new FirstlightTagPrecompiler)(<<<'BLADE'
<firstlight:chip-bar a11y-label="Bill details" :peek="$openedAt">
    <firstlight:date-picker native:model="serviceDate" label="DOS" />
    <firstlight:select :options="$providers" native:model="provider" label="Provider" />
</firstlight:chip-bar>
BLADE);

    expect($compiled)
        ->toContain('<x-native-firstlight-chip-bar a11y-label="Bill details" :peek="$openedAt">')
        ->toContain('<x-native-firstlight-date-picker')
        ->toContain('<x-native-firstlight-select')
        ->toContain('</x-native-firstlight-chip-bar>')
        ->not->toContain('<firstlight:');
});
