<?php

namespace FirstlightUI\Haptics;

use Illuminate\Container\Container;
use InvalidArgumentException;
use Throwable;

/**
 * Plays haptics called from PHP through the `Firstlight.Haptics.*` bridge
 * functions. Controls play their own touch haptics natively; PHP plays the
 * outcomes (success, warning, error) and app-specific moments.
 *
 * While PHP handles a user interaction, outcomes wait until it ends and only
 * the strongest one plays, so a failed save that also shows an error
 * Feedback buzzes once.
 */
class HapticsManager
{
    public const PLAY = 'Firstlight.Haptics.Play';

    public const SET_ENABLED = 'Firstlight.Haptics.SetEnabled';

    /** @var list<string> */
    public const IMPACT_WEIGHTS = ['light', 'medium', 'heavy', 'soft', 'rigid'];

    /** @var list<?bool> Nested dispatches inherit the initiating control's choice. */
    private array $confirmations = [];

    private ?Haptic $pendingOutcome = null;

    private bool $skipAutomaticConfirmation = false;

    public function play(Haptic|string $haptic): void
    {
        $haptic = Haptic::parse($haptic);

        if ($haptic === Haptic::None) {
            return;
        }

        if ($haptic->isOutcome() && $this->interacting()) {
            if ($haptic === Haptic::Success && $this->confirmation() === false) {
                return;
            }

            if ($haptic->outcomeRank() > ($this->pendingOutcome?->outcomeRank() ?? 0)) {
                $this->pendingOutcome = $haptic;
            }

            return;
        }

        $this->call(self::PLAY, ['haptic' => $haptic->value]);
    }

    public function success(): void
    {
        $this->play(Haptic::Success);
    }

    public function warning(): void
    {
        $this->play(Haptic::Warning);
    }

    public function error(): void
    {
        $this->play(Haptic::Error);
    }

    public function selection(): void
    {
        $this->play(Haptic::Selection);
    }

    /**
     * A physical impact: `light`, `medium`, `heavy`, `soft` or `rigid`, at an
     * intensity from 0 to 1.
     */
    public function impact(string $weight = 'medium', float $intensity = 1.0): void
    {
        if (! in_array($weight, self::IMPACT_WEIGHTS, true)) {
            throw new InvalidArgumentException(
                "Unknown impact weight [{$weight}]. Expected one of: ".implode(', ', self::IMPACT_WEIGHTS).'.'
            );
        }

        if (! is_finite($intensity) || $intensity < 0.0 || $intensity > 1.0) {
            throw new InvalidArgumentException('Impact intensity must be between 0 and 1.');
        }

        $this->call(self::PLAY, ['impact' => $weight, 'intensity' => $intensity]);
    }

    /**
     * Turns every Firstlight haptic on or off for this install, including the
     * ones controls play natively. The device remembers the choice; use it
     * for an in-app "Haptics" setting. The system haptics setting always
     * applies as well.
     */
    public function setEnabled(bool $enabled): void
    {
        $this->call(self::SET_ENABLED, ['enabled' => $enabled]);
    }

    /** The install preference, independent of OS settings and hardware. */
    public function isEnabled(): bool
    {
        $response = $this->call('Firstlight.Haptics.IsEnabled', []);

        return json_decode($response ?? '', true)['enabled'] ?? true;
    }

    /** @internal */
    public static function current(): ?self
    {
        $container = Container::getInstance();

        return $container->bound(self::class) ? $container->make(self::class) : null;
    }

    /** @internal Firstlight brackets each user interaction it dispatches. */
    public function beginInteraction(?bool $confirmation = null): void
    {
        $this->confirmations[] = $confirmation ?? $this->confirmationOverride();
    }

    /** @internal Keep the action choice separate from the app default across a dialog. */
    public function confirmationOverride(): ?bool
    {
        return $this->confirmations[count($this->confirmations) - 1] ?? null;
    }

    private function confirmation(): ?bool
    {
        $container = Container::getInstance();
        $config = $container->bound('config') ? $container->make('config') : null;

        $default = is_callable([$config, 'get']) ? $config->get('firstlight.haptics.confirmation') : null;

        return $this->confirmationOverride() ?? (is_bool($default) ? $default : null);
    }

    /** @internal Helpers without a Feedback are silent unless explicitly enabled. */
    public function confirm(): void
    {
        if ($this->interacting() && ! $this->skipAutomaticConfirmation && $this->confirmation() === true) {
            $this->success();
        }
    }

    /** @internal */
    public function discardSuccess(): void
    {
        if ($this->pendingOutcome === Haptic::Success) {
            $this->pendingOutcome = null;
        }
    }

    /** @internal */
    public function endInteraction(): void
    {
        array_pop($this->confirmations);
        if ($this->interacting()) {
            return;
        }

        $outcome = $this->pendingOutcome;
        $this->pendingOutcome = null;
        $this->skipAutomaticConfirmation = false;

        if ($outcome !== null) {
            $this->call(self::PLAY, ['haptic' => $outcome->value]);
        }
    }

    /** @internal Whether PHP is handling a tap, change or submit right now. */
    public function interacting(): bool
    {
        return $this->confirmations !== [];
    }

    /** @internal Plays only when a user interaction caused it, such as a Feedback's tone. */
    public function playForInteraction(Haptic $haptic, bool $play = true): void
    {
        if (! $this->interacting()) {
            return;
        }

        // A silent Feedback inside submit() must not acquire a helper buzz.
        $this->skipAutomaticConfirmation = true;
        if ($play) {
            $this->play($haptic);
        }
    }

    /** @param  array<string, mixed>  $payload */
    protected function call(string $function, array $payload): ?string
    {
        if (! function_exists('nativephp_call')) {
            return null;
        }

        // A haptic is fire and forget: a device without the plugin or without
        // a haptic engine must never break the interaction that played it.
        try {
            return nativephp_call($function, json_encode((object) $payload, JSON_THROW_ON_ERROR));
        } catch (Throwable) {
            return null;
        }
    }
}
