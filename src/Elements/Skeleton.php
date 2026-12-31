<?php

namespace FirstlightUI\Elements;

use InvalidArgumentException;
use Native\Mobile\Edge\CallbackRegistry;
use Native\Mobile\Edge\Element;

final class Skeleton extends Element
{
    protected string $type = 'firstlight.skeleton';

    private int $lines = 3;
    private bool $animated = true;

    public static function make(): static
    {
        return new static;
    }

    public function applyAttributes(array $attrs): void
    {
        foreach ([
            '_press', '_longPress', '_doubleTap', '_pressDown', '_pressUp', '_swipeDelete', '_navigate',
            '_change', '_submit', '_model', 'native:model', 'sync-mode', 'syncMode',
            'value', 'disabled', 'loading', 'a11y-hint', 'a11yHint',
        ] as $key) {
            if (array_key_exists($key, $attrs)) {
                throw new InvalidArgumentException("Firstlight Skeleton does not support `{$key}`.");
            }
        }

        if (array_key_exists('a11y-label', $attrs) || array_key_exists('a11yLabel', $attrs)) {
            $label = $attrs['a11y-label'] ?? $attrs['a11yLabel'] ?? null;
            if (! is_string($label) || trim($label) === '') {
                throw new InvalidArgumentException('Firstlight Skeleton requires a non-empty `a11y-label`.');
            }
            $this->a11yLabel($label);
        }

        if (array_key_exists('lines', $attrs)) {
            $lines = $attrs['lines'];
            if (is_string($lines) && ctype_digit($lines)) {
                $lines = (int) $lines;
            }
            $this->lines($lines);
        }
        if (array_key_exists('animated', $attrs)) {
            $this->animated($attrs['animated']);
        }
    }

    public function lines(mixed $lines): static
    {
        if (! is_int($lines) || $lines < 1 || $lines > 6) {
            throw new InvalidArgumentException('Firstlight Skeleton `lines` must be an integer from 1 to 6.');
        }
        $this->lines = $lines;

        return $this;
    }

    public function animated(mixed $animated = true): static
    {
        if (! is_bool($animated)) {
            throw new InvalidArgumentException('Firstlight Skeleton `animated` must be a boolean.');
        }
        $this->animated = $animated;

        return $this;
    }

    protected function resolveProps(CallbackRegistry $registry): array
    {
        // Fluent EDGE actions bypass applyAttributes(). Reject them before callback registration.
        if (isset($this->pressMethod) || isset($this->longPressMethod) || isset($this->doubleTapMethod)
            || isset($this->pressDownMethod) || isset($this->pressUpMethod) || isset($this->swipeDeleteMethod)
            || isset($this->navigateConfig)) {
            throw new InvalidArgumentException('Firstlight Skeleton is display-only and does not support actions or navigation.');
        }

        foreach (array_keys($this->extraProps + $this->darkProps) as $key) {
            if (str_starts_with($key, 'on_')) {
                throw new InvalidArgumentException("Firstlight Skeleton is display-only and does not support `{$key}`.");
            }
        }

        if (trim($this->extraProps['a11y_label'] ?? '') === '') {
            throw new InvalidArgumentException('Firstlight Skeleton requires a non-empty `a11y-label`.');
        }

        return ['lines' => $this->lines, 'animated' => $this->animated];
    }

    public function getStyle(): array
    {
        return [];
    }
}
