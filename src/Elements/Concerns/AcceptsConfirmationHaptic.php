<?php

namespace FirstlightUI\Elements\Concerns;

use FirstlightUI\Haptics\ConfirmationCallbacks;
use InvalidArgumentException;
use Native\Mobile\Edge\CallbackRegistry;

trait AcceptsConfirmationHaptic
{
    private ?bool $confirmationHaptic = null;

    private ?string $originalPress = null;

    public function confirmationHaptic(?bool $enabled): static
    {
        $this->confirmationHaptic = $enabled;

        return $this;
    }

    private function applyConfirmationHaptic(array $attrs): array
    {
        foreach (['confirmation-haptic', 'confirmationHaptic'] as $name) {
            if (array_key_exists($name, $attrs)) {
                $this->confirmationHaptic(match ($attrs[$name]) {
                    'on', true => true,
                    'off', false => false,
                    'inherit', null => null,
                    default => throw new InvalidArgumentException('`confirmation-haptic` must be on, off or inherit.'),
                });
                unset($attrs[$name]);
            }
        }

        return $attrs;
    }

    public function onPress(string $method): static
    {
        parent::onPress($method);
        $this->originalPress = $this->pressMethod;

        return $this;
    }

    public function getResolvedProps(CallbackRegistry $registry): array
    {
        $callbacks = ConfirmationCallbacks::forAction($registry, $this->confirmationHaptic);
        // EDGE registers node-level presses separately, after resolving props.
        if ($this->originalPress !== null) {
            $this->pressMethod = $this->originalPress;
            if ($callbacks instanceof ConfirmationCallbacks && trim($this->originalPress) !== '') {
                $callbacks->register($this->originalPress);
                $this->pressMethod = $callbacks->key($this->originalPress);
            }
        }

        return parent::getResolvedProps($callbacks);
    }
}
