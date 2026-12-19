<?php

namespace FirstlightUI\Elements;

use InvalidArgumentException;
use Native\Mobile\Edge\CallbackRegistry;
use Native\Mobile\Edge\Element;

class ListContainer extends \Native\Mobile\UI\Elements\NativeList
{
    use Concerns\AcceptsConfirmationHaptic;

    protected string $type = 'firstlight.list';

    /** @var list<string> */
    private const ALLOWED_CHILD_TYPES = [
        'firstlight.list-item',
        'list_section',
    ];

    /** @var list<string> */
    private const UNSUPPORTED_ATTRIBUTES = [
        'horizontal',
        'value',
        'sync-mode',
        'syncMode',
        '_change',
        '_press',
        '_submit',
        'label',
        'helper',
        'error',
        'required',
        'disabled',
        'loading',
        'options',
        'icon',
        'font',
        'line-height',
        'lineHeight',
        'line-height-px',
        'lineHeightPx',
        '_longPress',
        '_doubleTap',
        '_pressDown',
        '_pressUp',
        '_navigate',
    ];

    public function applyAttributes(array $attrs): void
    {
        $attrs = $this->applyConfirmationHaptic($attrs);

        foreach (self::UNSUPPORTED_ATTRIBUTES as $attribute) {
            if (array_key_exists($attribute, $attrs)) {
                throw new InvalidArgumentException(
                    "Firstlight List does not support `{$attribute}`."
                );
            }
        }

        foreach (['separator', 'plain', 'shows-indicators', 'showsIndicators'] as $attribute) {
            if (! array_key_exists($attribute, $attrs)) {
                continue;
            }

            if (! is_bool($attrs[$attribute])) {
                throw new InvalidArgumentException(
                    "Firstlight List `{$attribute}` must be a boolean."
                );
            }
        }

        foreach (['content-inset-bottom', 'contentInsetBottom'] as $attribute) {
            if (array_key_exists($attribute, $attrs) && $attrs[$attribute] !== null) {
                if (! is_int($attrs[$attribute]) && ! is_float($attrs[$attribute])) {
                    throw new InvalidArgumentException(
                        'Firstlight List `content-inset-bottom` must be a number; bind it, as in `:content-inset-bottom="64"`.'
                    );
                }

                $this->contentInsetBottom($attrs[$attribute]);
            }
        }

        parent::applyAttributes($attrs);
    }

    /**
     * Space after the last row, inside the scroll view, in points on iOS and
     * dp on Android: rows still scroll under a floating action, and the end
     * of the list stops above it, whether or not the list scrolls. On
     * Android the list also clears a Firstlight Toolbar on its own.
     */
    public function contentInsetBottom(int|float $points): static
    {
        if (! is_finite((float) $points) || $points < 0) {
            throw new InvalidArgumentException(
                'Firstlight List `content-inset-bottom` must be a finite number of points, 0 or more.'
            );
        }

        $this->listProps['content_inset_bottom'] = (float) $points;

        return $this;
    }

    protected function resolveProps(CallbackRegistry $registry): array
    {
        $this->assertAllowedChildren();

        return parent::resolveProps($registry);
    }

    private function assertAllowedChildren(): void
    {
        foreach ($this->children as $child) {
            if (! $child instanceof Element) {
                throw new InvalidArgumentException(
                    'Firstlight List accepts only List Item and List Section children.'
                );
            }

            if (! in_array($child->getType(), self::ALLOWED_CHILD_TYPES, true)) {
                throw new InvalidArgumentException(
                    'Firstlight List accepts only List Item and List Section children.'
                );
            }
        }
    }
}
