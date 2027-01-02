<?php

namespace FirstlightUI\Elements;

use FirstlightUI\Support\Chrome;
use Illuminate\Container\Container;
use Native\Mobile\Edge\CallbackRegistry;
use Native\Mobile\Edge\Element;

final class FeedbackCenter extends Element
{
    protected string $type = 'firstlight.feedback-center';

    public static function make(Element ...$children): static
    {
        $element = new static;
        $element->children = $children;

        return $element;
    }

    public function getLayout(): array
    {
        return [];
    }

    public function getStyle(): array
    {
        return [];
    }

    protected function resolveProps(CallbackRegistry $registry): array
    {
        return match (data_get(Container::getInstance(), 'config.firstlight.feedback.position')) {
            'top' => ['position' => 'top'],
            'corner' => [
                'position' => 'corner',
                'done_label' => Chrome::string('done'),
                'problem_label' => Chrome::string('problem'),
                'show_hint' => Chrome::string('show_message'),
                'close_label' => Chrome::string('close'),
            ],
            default => [],
        };
    }
}
