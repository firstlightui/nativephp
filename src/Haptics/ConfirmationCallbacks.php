<?php

namespace FirstlightUI\Haptics;

use Native\Mobile\Edge\CallbackRegistry;

/**
 * EDGE keys callbacks by expression, so two controls calling save() would
 * otherwise share a preference. Register a distinct key in the owning
 * registry while preserving its parser, scope, callback kind and arguments.
 */
final class ConfirmationCallbacks extends CallbackRegistry
{
    private function __construct(private readonly CallbackRegistry $owner, private readonly bool $enabled) {}

    public function register(string $expression, ?string $kind = null): int
    {
        $key = $this->key($expression);
        $id = $this->owner->register($key, $kind);
        if (is_string($this->owner->map[$id])) {
            $this->owner->map[$id] = $this->owner->parseExpression($expression) + ['confirmationHaptic' => $this->enabled];
        }

        return $id;
    }

    public function key(string $expression): string
    {
        // Native::press('save') also looks up expressions starting with save(.
        if (! str_contains($expression, '(') && ! str_starts_with($expression, '$')) {
            $expression .= '()';
        }

        return $expression."\x1Fconfirmation:".($this->enabled ? 'on' : 'off');
    }

    public function kind(int $id): ?string
    {
        return $this->owner->kind($id);
    }

    public static function forAction(CallbackRegistry $registry, ?bool $enabled): CallbackRegistry
    {
        if ($enabled === null) {
            return $registry;
        }

        return new self($registry instanceof self ? $registry->owner : $registry, $enabled);
    }
}
