<?php

namespace FirstlightUI\Concerns;

use FirstlightUI\Facades\Feedback;
use FirstlightUI\Haptics\HapticsManager;
use Illuminate\Validation\ValidationException;

trait SubmitsForms
{
    public bool $submitting = false;

    public function submit(
        callable $action,
        ?string $successMessage = null,
        bool $validate = true,
    ): bool {
        if ($this->submitting) {
            return false;
        }

        $this->submitting = true;

        try {
            if ($validate) {
                $this->validate();
            }

            $result = $action();

            if ($successMessage !== null && trim($successMessage) !== '') {
                Feedback::success($successMessage)->send();
            } elseif ($result !== false) {
                HapticsManager::current()?->confirm();
            }

            return true;
        } catch (ValidationException $exception) {
            // The action may fail the form itself, for example with
            // ValidationException::withMessages(['form' => ...]).
            if (method_exists($this, 'storeValidationException')) {
                $this->storeValidationException($exception);
            }

            return false;
        } finally {
            $this->submitting = false;
        }
    }
}
