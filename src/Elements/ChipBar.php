<?php

namespace FirstlightUI\Elements;

use InvalidArgumentException;
use Native\Mobile\Edge\CallbackRegistry;
use Native\Mobile\Edge\Element;

/**
 * One horizontally scrolling row of picker chips, such as the date of
 * service, provider and fee schedule of a bill. Its Select and Date Picker
 * children always present as chips. With `peek`, the row slides a little
 * once per token to show that more chips are off screen, unless motion is
 * reduced or the user touches it first.
 */
final class ChipBar extends Element
{
    protected string $type = 'firstlight.chip-bar';

    /** @var list<string> */
    private const UNSUPPORTED_ATTRIBUTES = [
        'label', 'value', 'native:model', 'options', 'variant', 'helper', 'error',
        'required', 'disabled', 'loading', 'icon', 'size', 'scrollable', 'horizontal',
        'a11y-hint', 'a11yHint',
        '_press', '_change', '_submit', '_longPress', '_doubleTap', '_navigate',
    ];

    /** @var array<string, string> */
    private array $barProps = [];

    public static function make(Element ...$children): static
    {
        $bar = new static;
        $bar->children = $children;

        return $bar;
    }

    public function applyAttributes(array $attrs): void
    {
        foreach (self::UNSUPPORTED_ATTRIBUTES as $attribute) {
            if (array_key_exists($attribute, $attrs)) {
                throw new InvalidArgumentException("Firstlight Chip Bar does not support `{$attribute}`.");
            }
        }

        $label = $attrs['a11y-label'] ?? $attrs['a11yLabel'] ?? null;
        if ($label !== null) {
            if (! is_string($label)) {
                throw new InvalidArgumentException('Firstlight Chip Bar `a11y-label` must be a non-empty string.');
            }
            $this->a11yLabel($label);
        }

        if (array_key_exists('peek', $attrs)) {
            if (! is_string($attrs['peek']) && ! is_int($attrs['peek']) && $attrs['peek'] !== null) {
                throw new InvalidArgumentException('Firstlight Chip Bar `peek` must be a string, an integer or null.');
            }
            $this->peek($attrs['peek']);
        }
    }

    /** Names the row for VoiceOver and TalkBack, such as "Bill details". */
    public function a11yLabel(string $value): static
    {
        if (trim($value) === '') {
            throw new InvalidArgumentException('Firstlight Chip Bar `a11y-label` must be a non-empty string.');
        }
        $this->barProps['a11y_label'] = $value;

        return $this;
    }

    /**
     * Peek once for this token: a new token, such as a fresh one each time a
     * sheet opens, peeks again; republishing the same one does nothing.
     * Null or "" turns the peek off.
     */
    public function peek(string|int|null $token): static
    {
        if ($token === null || $token === '') {
            unset($this->barProps['peek']);
        } else {
            $this->barProps['peek'] = (string) $token;
        }

        return $this;
    }

    protected function resolveProps(CallbackRegistry $registry): array
    {
        if (! isset($this->barProps['a11y_label'])) {
            throw new InvalidArgumentException('Firstlight Chip Bar requires an `a11y-label`.');
        }

        if ($this->children === []) {
            throw new InvalidArgumentException('Firstlight Chip Bar requires at least one Select or Date Picker.');
        }

        foreach ($this->children as $child) {
            if (! $child instanceof Select && ! $child instanceof DatePicker) {
                throw new InvalidArgumentException('Firstlight Chip Bar accepts only Select and Date Picker children.');
            }

            $child->presentAsChip();
        }

        return $this->barProps;
    }
}
