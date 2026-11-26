package org.develz.crawl;

import android.content.Context;
import android.content.res.Configuration;
import android.content.res.Resources;
import android.os.Build;
import android.os.LocaleList;

import java.util.List;
import java.util.Locale;

/**
 * Resolves the application language strictly from the first entry in the
 * system's preferred language list:
 * - Any Chinese primary language (zh, zh-CN, zh-SG, zh-Hans, zh-Hant, zh-HK, zh-TW, zh-MO) -> "zh" (Simplified Chinese)
 * - English or any non-Chinese primary language (including [en-US, zh-CN], [ja-JP, zh-TW]) -> "en" (English)
 */
public final class LocaleHelper {

    public static final String LANG_ZH = "zh";
    public static final String LANG_EN = "en";

    private LocaleHelper() {}

    /**
     * Resolves target language from a single primary locale.
     */
    public static String resolvePrimaryLanguage(Locale primary) {
        if (primary == null) {
            return LANG_EN;
        }
        return resolvePrimaryLanguageTag(primary.getLanguage());
    }

    /**
     * Resolves target language from an ordered list of BCP-47 language tags,
     * inspecting ONLY the first non-empty entry (never scanning fallback candidates).
     */
    public static String resolveFromLanguageTags(List<String> tags) {
        if (tags == null || tags.isEmpty()) {
            return LANG_EN;
        }
        return resolvePrimaryLanguageTag(tags.get(0));
    }

    /**
     * Resolves target language from a single raw language tag or subtag.
     */
    public static String resolvePrimaryLanguageTag(String tag) {
        if (tag == null) {
            return LANG_EN;
        }
        String normalized = tag.trim().replace('_', '-').toLowerCase(Locale.ROOT);
        if (normalized.isEmpty()) {
            return LANG_EN;
        }
        int sep = normalized.indexOf('-');
        String primarySubtag = (sep >= 0) ? normalized.substring(0, sep) : normalized;
        return LANG_ZH.equals(primarySubtag) ? LANG_ZH : LANG_EN;
    }

    /**
     * Reads the system's true primary UI locale (not an app-overridden locale).
     */
    @SuppressWarnings("deprecation")
    public static Locale getSystemPrimaryLocale() {
        Configuration sysConfig = Resources.getSystem().getConfiguration();
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            LocaleList locales = sysConfig.getLocales();
            if (!locales.isEmpty()) {
                return locales.get(0);
            }
        }
        return sysConfig.locale;
    }

    /**
     * Returns "zh" or "en" based strictly on the system's primary preferred language.
     */
    public static String resolveSystemLanguage() {
        return resolvePrimaryLanguage(getSystemPrimaryLocale());
    }

    /**
     * Returns the Locale object to apply to Android resources.
     */
    public static Locale targetLocale(String lang) {
        return LANG_ZH.equals(lang) ? Locale.SIMPLIFIED_CHINESE : Locale.ENGLISH;
    }

    /**
     * Wraps a Context with a Configuration locked to the resolved single locale
     * so Android's resource resolver cannot fall through to secondary candidates.
     */
    public static Context wrap(Context base) {
        String lang = resolveSystemLanguage();
        Locale target = targetLocale(lang);
        Configuration config = new Configuration(base.getResources().getConfiguration());
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            config.setLocales(new LocaleList(target));
        } else {
            config.setLocale(target);
        }
        return base.createConfigurationContext(config);
    }
}
