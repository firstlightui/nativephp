<?php

namespace FirstlightUI\Elements;

use DateTimeZone;
use FirstlightUI\Support\Chrome;
use FirstlightUI\Validation\FieldErrorBinder;
use InvalidArgumentException;
use Native\Mobile\Edge\CallbackRegistry;
use Native\Mobile\Edge\Element;
use Throwable;

final class DatePicker extends Element
{
    use Concerns\AcceptsConfirmationHaptic;

    protected string $type = 'firstlight.date-picker';

    private const EXCLUDED_ATTRIBUTES = [
        'mode', 'picker-style', 'pickerStyle', 'display-style', 'displayStyle',
        'hour-format', 'hourFormat', 'clearable', 'title', 'confirm-label',
        'confirmLabel', 'cancel-label', 'cancelLabel', 'icon', 'icon-ios',
        'iconIos', 'icon-android', 'iconAndroid', 'range', 'loading', 'tone',
        'size', 'time', 'datetime', '_press', '_submit', '_clear',
        '_longPress', '_doubleTap', '_pressDown', '_pressUp', '_navigate',
    ];

    /** @var array<string, bool|string> */
    private array $inputProps = [
        'has_value' => false,
        'value' => '',
        'label' => '',
        'placeholder' => '',
        'helper' => '',
        'error' => '',
        'required' => false,
        'disabled' => false,
    ];

    private ?string $changeCallback = null;

    public static function make(): static
    {
        return new static;
    }

    public function applyAttributes(array $attrs): void
    {
        $attrs = $this->applyConfirmationHaptic($attrs);

        foreach (self::EXCLUDED_ATTRIBUTES as $attribute) {
            if (array_key_exists($attribute, $attrs)) {
                throw new InvalidArgumentException("Date Picker does not support the `{$attribute}` attribute.");
            }
        }

        if (array_key_exists('value', $attrs)) {
            $this->value($attrs['value']);
        }

        foreach (['label', 'placeholder', 'helper', 'error', 'variant', 'display-text', 'displayText'] as $attribute) {
            if (array_key_exists($attribute, $attrs)) {
                $method = $attribute === 'display-text' ? 'displayText' : $attribute;
                $this->{$method}($this->strictString($attribute, $attrs[$attribute]));
            }
        }

        foreach (['min', 'max'] as $attribute) {
            if (array_key_exists($attribute, $attrs)) {
                $this->{$attribute}($attrs[$attribute]);
            }
        }

        foreach (['required', 'disabled'] as $attribute) {
            if (array_key_exists($attribute, $attrs)) {
                if (! is_bool($attrs[$attribute])) {
                    throw new InvalidArgumentException("Date Picker `{$attribute}` must be a boolean.");
                }

                $this->{$attribute}($attrs[$attribute]);
            }
        }

        if (array_key_exists('locale', $attrs)) {
            $this->locale($attrs['locale']);
        }
        if (array_key_exists('timezone', $attrs)) {
            $this->timezone($attrs['timezone']);
        }
        if (array_key_exists('first-day-of-week', $attrs) || array_key_exists('firstDayOfWeek', $attrs)) {
            $this->firstDayOfWeek($attrs['first-day-of-week'] ?? $attrs['firstDayOfWeek']);
        }

        if (array_key_exists('sync-mode', $attrs) || array_key_exists('syncMode', $attrs)) {
            $this->syncMode($this->strictString('sync-mode', $attrs['sync-mode'] ?? $attrs['syncMode']));
        }

        foreach (['a11y-label', 'a11yLabel', 'a11y-hint', 'a11yHint'] as $attribute) {
            if (array_key_exists($attribute, $attrs) && ! is_string($attrs[$attribute])) {
                throw new InvalidArgumentException("Date Picker {$attribute} must be a string.");
            }
        }
        $this->applyA11yAttributes($attrs);
        FieldErrorBinder::apply($this, $attrs);
    }

    public function value(mixed $value): static
    {
        if ($value === null) {
            $this->inputProps['has_value'] = false;
            $this->inputProps['value'] = '';

            return $this;
        }

        $this->inputProps['has_value'] = true;
        $this->inputProps['value'] = $this->canonicalDate('value', $value);

        return $this;
    }

    public function min(mixed $value): static
    {
        if ($value === null) {
            unset($this->inputProps['min']);

            return $this;
        }

        $this->inputProps['min'] = $this->canonicalDate('min', $value);

        return $this;
    }

    public function max(mixed $value): static
    {
        if ($value === null) {
            unset($this->inputProps['max']);

            return $this;
        }

        $this->inputProps['max'] = $this->canonicalDate('max', $value);

        return $this;
    }

    public function label(string $value): static
    {
        $this->inputProps['label'] = $value;

        return $this;
    }

    public function placeholder(string $value): static
    {
        $this->inputProps['placeholder'] = $value;

        return $this;
    }

    public function variant(string $value): static
    {
        if (! in_array($value, ['field', 'chip'], true)) {
            throw new InvalidArgumentException('Date Picker does not support this variant; use field or chip.');
        }
        $this->inputProps['variant'] = $value;

        return $this;
    }

    /** A Chip Bar presents its Date Pickers as chips; an explicit field variant there is a mistake. */
    public function presentAsChip(): void
    {
        if (($this->inputProps['variant'] ?? 'chip') !== 'chip') {
            throw new InvalidArgumentException('Date Picker in a Chip Bar is always a chip; remove `variant="field"`.');
        }
        $this->inputProps['variant'] = 'chip';
    }

    public function displayText(string $value): static
    {
        if (trim($value) === '') {
            throw new InvalidArgumentException('Date Picker `display-text` must be non-empty.');
        }
        $this->inputProps['display_text'] = $value;

        return $this;
    }

    public function helper(string $value): static
    {
        $this->inputProps['helper'] = $value;

        return $this;
    }

    public function error(string $value): static
    {
        $this->inputProps['error'] = $value;

        return $this;
    }

    public function required(bool $value = true): static
    {
        $this->inputProps['required'] = $value;

        return $this;
    }

    public function disabled(bool $value = true): static
    {
        $this->inputProps['disabled'] = $value;

        return $this;
    }

    public function locale(mixed $value): static
    {
        if (! is_string($value) || ! $this->isValidLanguageTag($value)) {
            throw new InvalidArgumentException('Date Picker `locale` must be a valid non-empty BCP-47 language tag.');
        }

        $this->inputProps['locale'] = $value;

        return $this;
    }

    public function timezone(mixed $value): static
    {
        if (! is_string($value) || $value === '' || ! in_array($value, DateTimeZone::listIdentifiers(DateTimeZone::ALL_WITH_BC), true)) {
            throw new InvalidArgumentException('Date Picker `timezone` must be a valid IANA timezone identifier.');
        }

        $this->inputProps['timezone'] = $value;

        return $this;
    }

    /**
     * The weekday the calendar's weeks start on. Without it, the calendar follows the device's
     * region and first-day-of-week setting, not `locale`.
     */
    public function firstDayOfWeek(mixed $value): static
    {
        $days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
        if (! in_array($value, $days, true)) {
            throw new InvalidArgumentException('Date Picker `first-day-of-week` must be a lowercase English weekday name, such as `monday`.');
        }

        $this->inputProps['first_day_of_week'] = $value;

        return $this;
    }

    public function syncMode(string $value): static
    {
        if ($value !== 'live') {
            throw new InvalidArgumentException('Date Picker supports only native:model or native:model.live synchronization.');
        }

        return $this;
    }

    public function onChange(string $method): static
    {
        $this->changeCallback = $method;

        return $this;
    }

    protected function resolveProps(CallbackRegistry $registry): array
    {
        if (isset($this->inputProps['display_text']) && (
            ($this->inputProps['variant'] ?? 'field') !== 'chip' || ! $this->inputProps['has_value']
        )) {
            throw new InvalidArgumentException('Date Picker `display-text` requires a chip with an accepted date.');
        }
        $this->validateBounds();
        $this->warnWhenUnlabelled();
        $props = Chrome::withPickerChrome($this->inputProps);

        if ($this->changeCallback !== null) {
            $props['on_change'] = $registry->register($this->changeCallback);
        }

        return $props;
    }

    public function getStyle(): array
    {
        return [];
    }

    public function getLayout(): array
    {
        $layout = parent::getLayout();
        unset($layout['padding']);

        return $layout;
    }

    private function strictString(string $attribute, mixed $value): string
    {
        if (! is_string($value)) {
            throw new InvalidArgumentException("Date Picker `{$attribute}` must be a string.");
        }

        return $value;
    }

    private function canonicalDate(string $attribute, mixed $value): string
    {
        if (! is_string($value)
            || preg_match('/^(\d{4})-(\d{2})-(\d{2})$/D', $value, $matches) !== 1
            || (int) $matches[1] < 1
            || ! checkdate((int) $matches[2], (int) $matches[3], (int) $matches[1])) {
            throw new InvalidArgumentException(
                "Date Picker `{$attribute}` must be a canonical `YYYY-MM-DD` string or null."
            );
        }

        return $value;
    }

    private function validateBounds(): void
    {
        $value = $this->inputProps['has_value'] ? $this->inputProps['value'] : null;
        $min = $this->inputProps['min'] ?? null;
        $max = $this->inputProps['max'] ?? null;

        if ($min !== null && $max !== null && $min > $max) {
            throw new InvalidArgumentException('Date Picker `min` must not be after `max`.');
        }
        if ($value !== null && $min !== null && $value < $min) {
            throw new InvalidArgumentException('Date Picker `value` must not be before `min`.');
        }
        if ($value !== null && $max !== null && $value > $max) {
            throw new InvalidArgumentException('Date Picker `value` must not be after `max`.');
        }
    }

    private function isValidLanguageTag(string $value): bool
    {
        if ($value === '' || strlen($value) > 255) {
            return false;
        }

        $grandfathered = [
            'en-GB-oed', 'i-ami', 'i-bnn', 'i-default', 'i-enochian', 'i-hak',
            'i-klingon', 'i-lux', 'i-mingo', 'i-navajo', 'i-pwn', 'i-tao',
            'i-tay', 'i-tsu', 'sgn-BE-FR', 'sgn-BE-NL', 'sgn-CH-DE',
            'art-lojban', 'cel-gaulish', 'no-bok', 'no-nyn', 'zh-guoyu',
            'zh-hakka', 'zh-min', 'zh-min-nan', 'zh-xiang',
        ];

        if (in_array($value, $grandfathered, true)) {
            return true;
        }

        $language = '(?:[A-Za-z]{2,3}(?:-[A-Za-z]{3}){0,3}|[A-Za-z]{4}|[A-Za-z]{5,8})';
        $script = '(?:-[A-Za-z]{4})?';
        $region = '(?:-(?:[A-Za-z]{2}|\d{3}))?';
        $variant = '(?:-(?:[A-Za-z0-9]{5,8}|\d[A-Za-z0-9]{3}))*';
        $extension = '(?:-[0-9A-WY-Za-wy-z](?:-[A-Za-z0-9]{2,8})+)';
        $privateUse = '(?:-x(?:-[A-Za-z0-9]{1,8})+)?';

        return preg_match("/^(?:{$language}{$script}{$region}{$variant}(?:{$extension})*{$privateUse}|x(?:-[A-Za-z0-9]{1,8})+)$/D", $value) === 1;
    }

    private function warnWhenUnlabelled(): void
    {
        $label = trim((string) $this->inputProps['label']);
        $a11yLabel = trim((string) ($this->extraProps['a11y_label'] ?? ''));

        if ($label !== '' || $a11yLabel !== '' || $this->applicationIsProduction()) {
            return;
        }

        trigger_error('Firstlight Date Picker requires a visible `label` or `a11y-label`.', E_USER_WARNING);
    }

    private function applicationIsProduction(): bool
    {
        if (! function_exists('app')) {
            return false;
        }

        try {
            $application = app();

            return is_object($application)
                && method_exists($application, 'isProduction')
                && $application->isProduction();
        } catch (Throwable) {
            return false;
        }
    }
}
