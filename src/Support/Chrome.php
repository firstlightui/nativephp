<?php

namespace FirstlightUI\Support;

use DateTimeZone;
use Illuminate\Container\Container;
use Illuminate\Contracts\Translation\Translator;
use Illuminate\Translation\MessageSelector;
use InvalidArgumentException;
use Throwable;

final class Chrome
{
    /** @var array<string, string> */
    public const STRINGS = [
        'confirm' => 'Confirm',
        'cancel' => 'Cancel',
        'ok' => 'OK',
        'dismiss' => 'Dismiss',
        'close' => 'Close',
        'dismiss_feedback' => 'Dismiss feedback',
        'problem' => 'Problem',
        'show_message' => 'Show message',
        'clear' => 'Clear',
        'clear_search' => 'Clear search',
        'clear_text' => 'Clear text',
        'skip' => 'Skip',
        'done' => 'Done',
        'crop' => 'Crop',
        'zoom_in' => 'Zoom in',
        'zoom_out' => 'Zoom out',
        'move_crop_left' => 'Move crop left',
        'move_crop_right' => 'Move crop right',
        'move_crop_up' => 'Move crop up',
        'move_crop_down' => 'Move crop down',
        'move_up' => 'Move up',
        'move_down' => 'Move down',
        'move_to' => 'Move to :section',
        'locked' => 'Locked',
        'position' => ':position of :count',
        'choose_media' => 'Choose media',
        'photo_library' => 'Photo Library',
        'camera' => 'Camera',
        'browse_files' => 'Browse Files',
        'show_password' => 'Show password',
        'hide_password' => 'Hide password',
        'indent' => 'Indent',
        'outdent' => 'Outdent',
        'undo' => 'Undo',
        'redo' => 'Redo',
        'toggle_comment' => 'Toggle comment',
        'insert_left_brace' => 'Insert left brace',
        'insert_right_brace' => 'Insert right brace',
        'insert_left_bracket' => 'Insert left bracket',
        'insert_right_bracket' => 'Insert right bracket',
        'insert_left_parenthesis' => 'Insert left parenthesis',
        'insert_right_parenthesis' => 'Insert right parenthesis',
        'insert_double_quote' => 'Insert double quote',
        'insert_single_quote' => 'Insert single quote',
        'insert_colon' => 'Insert colon',
        'insert_comma' => 'Insert comma',
        'insert_hyphen' => 'Insert hyphen',
        'insert_hash' => 'Insert hash',
        'insert_vertical_bar' => 'Insert vertical bar',
        'insert_equals' => 'Insert equals sign',
        'insert_dollar_sign' => 'Insert dollar sign',
        'insert_underscore' => 'Insert underscore',
        'discard' => 'Discard',
        'restore_anyway' => 'Restore anyway',
        'draft_restored' => 'Restored your unsaved changes.',
        'draft_changed' => "This changed since you last edited it. Your unsaved changes weren't restored.",
        'try_again' => 'Try again',
        'freshness_updated' => 'Updated :when',
        'freshness_updated_at' => 'Updated at :time',
        'freshness_showing' => 'Showing data from :time',
        'freshness_offline_empty' => "You're offline. This will load when you're back online.",
        'freshness_refresh_failed' => "Couldn't refresh.",
        'freshness_failed_showing' => ':reason Showing data from :time.',
        'freshness_load_failed' => "Couldn't load this.",
        'connectivity_offline' => 'Offline',
        'connectivity_offline_waiting' => 'Offline · :count waiting to sync',
        'connectivity_syncing' => 'Syncing :count change…|Syncing :count changes…',
        'connectivity_failed' => ':count failed to sync',
        'sync_succeeded' => 'Synced :count change.|Synced :count changes.',
        'sync_failed' => ':count change failed to sync.|:count changes failed to sync.',
        'sync_review' => 'Review',
        'sync_waiting_label' => 'Waiting to sync',
        'sync_failed_label' => 'Failed to sync',
        'chat_copy' => 'Copy',
        'chat_retry' => 'Try again',
        'chat_not_sent' => 'Not sent',
        'chat_sending' => 'Sending',
        'chat_sent' => 'Sent',
        'chat_delivered' => 'Delivered',
        'chat_read' => 'Read',
        'chat_you' => 'You',
        'chat_new_messages' => 'New messages',
        'chat_typing_one' => ':name is typing',
        'chat_typing_two' => ':first and :second are typing',
        'chat_typing_many' => 'Several people are typing',
        'chat_read_by_one' => 'Read by :name',
        'chat_read_by_two' => 'Read by :first and :second',
        'chat_read_by_many' => 'Read by :name and :count other|Read by :name and :count others',
        'chat_photos' => ':count photo|:count photos',
        'chat_file' => 'File, :name, :size',
        'chat_open_attachment' => 'Open :name',
        'chat_send' => 'Send',
        'chat_attach' => 'Attach',
        'chat_remove_attachment' => 'Remove :name',
    ];

    /** @param  array<string, string>  $replace  Values for `:name` placeholders. */
    public static function string(string $key, array $replace = []): string
    {
        if (! array_key_exists($key, self::STRINGS)) {
            throw new InvalidArgumentException("Unknown Firstlight chrome string [{$key}].");
        }

        $translator = self::translator();
        if ($translator !== null) {
            $translated = $translator->get('firstlight::chrome.'.$key, $replace);
            if (is_string($translated)
                && $translated !== ''
                && $translated !== 'firstlight::chrome.'.$key) {
                return $translated;
            }
        }

        $pairs = [];
        foreach ($replace as $name => $value) {
            $pairs[':'.$name] = $value;
        }

        return strtr(self::STRINGS[$key], $pairs);
    }

    /**
     * A string with plural forms for $count, such as "Synced 3 changes.".
     * `:count` is replaced along with $replace.
     *
     * @param  array<string, string>  $replace
     */
    public static function choice(string $key, int $count, array $replace = []): string
    {
        if (! array_key_exists($key, self::STRINGS)) {
            throw new InvalidArgumentException("Unknown Firstlight chrome string [{$key}].");
        }

        $replace['count'] = (string) $count;
        $translator = self::translator();

        if ($translator !== null) {
            try {
                $translated = $translator->choice('firstlight::chrome.'.$key, $count, $replace);

                if (is_string($translated)
                    && $translated !== ''
                    && $translated !== 'firstlight::chrome.'.$key) {
                    return $translated;
                }
            } catch (Throwable) {
            }
        }

        $pairs = [];
        foreach ($replace as $name => $value) {
            $pairs[':'.$name] = $value;
        }

        return strtr((new MessageSelector)->choose(self::STRINGS[$key], $count, 'en'), $pairs);
    }

    public static function applicationLocale(): ?string
    {
        $translator = self::translator();
        if ($translator === null || ! method_exists($translator, 'getLocale')) {
            return null;
        }

        try {
            $locale = $translator->getLocale();
        } catch (Throwable) {
            return null;
        }

        if (! is_string($locale) || $locale === '') {
            return null;
        }

        $mapped = str_replace('_', '-', explode('.', $locale)[0]);

        return self::isValidLanguageTag($mapped) ? $mapped : null;
    }

    public static function applicationTimezone(): ?string
    {
        $timezone = self::configValue('app.timezone');
        if (! is_string($timezone) || $timezone === '') {
            return null;
        }

        if (! in_array($timezone, DateTimeZone::listIdentifiers(DateTimeZone::ALL_WITH_BC), true)) {
            return null;
        }

        return $timezone;
    }

    /**
     * @param  array<string, mixed>  $props
     * @return array<string, mixed>
     */
    public static function withPickerChrome(array $props): array
    {
        $props['confirm_label'] = self::string('confirm');
        $props['cancel_label'] = self::string('cancel');

        if (! array_key_exists('locale', $props)) {
            $locale = self::applicationLocale();
            if ($locale !== null) {
                $props['locale'] = $locale;
            }
        }

        if (! array_key_exists('timezone', $props)) {
            $timezone = self::applicationTimezone();
            if ($timezone !== null) {
                $props['timezone'] = $timezone;
            }
        }

        return $props;
    }

    private static function translator(): ?Translator
    {
        $container = self::container();
        if ($container === null || ! $container->bound('translator')) {
            return null;
        }

        try {
            $translator = $container->make('translator');
        } catch (Throwable) {
            return null;
        }

        return $translator instanceof Translator ? $translator : null;
    }

    private static function configValue(string $key): mixed
    {
        $container = self::container();
        if ($container === null || ! $container->bound('config')) {
            return null;
        }

        try {
            $config = $container->make('config');
        } catch (Throwable) {
            return null;
        }

        if (is_object($config) && method_exists($config, 'get')) {
            return $config->get($key);
        }

        return null;
    }

    private static function container(): ?Container
    {
        try {
            $container = Container::getInstance();
        } catch (Throwable) {
            return null;
        }

        return $container instanceof Container ? $container : null;
    }

    private static function isValidLanguageTag(string $value): bool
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
}
