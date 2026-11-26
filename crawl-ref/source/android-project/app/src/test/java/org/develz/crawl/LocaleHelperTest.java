package org.develz.crawl;

import org.junit.Test;

import java.util.Arrays;
import java.util.Collections;
import java.util.Locale;

import static org.junit.Assert.assertEquals;

public class LocaleHelperTest {

    @Test
    public void chinesePrimaryVariantsMapToSimplifiedChinese() {
        assertEquals("zh", LocaleHelper.resolvePrimaryLanguageTag("zh"));
        assertEquals("zh", LocaleHelper.resolvePrimaryLanguageTag("zh-CN"));
        assertEquals("zh", LocaleHelper.resolvePrimaryLanguageTag("zh_CN"));
        assertEquals("zh", LocaleHelper.resolvePrimaryLanguageTag("zh-SG"));
        assertEquals("zh", LocaleHelper.resolvePrimaryLanguageTag("zh-Hans"));
        assertEquals("zh", LocaleHelper.resolvePrimaryLanguageTag("zh-Hant"));
        assertEquals("zh", LocaleHelper.resolvePrimaryLanguageTag("zh-Hant-TW"));
        assertEquals("zh", LocaleHelper.resolvePrimaryLanguageTag("zh-HK"));
        assertEquals("zh", LocaleHelper.resolvePrimaryLanguageTag("zh-MO"));
        assertEquals("zh", LocaleHelper.resolvePrimaryLanguageTag("ZH-tw"));
        assertEquals("zh", LocaleHelper.resolveFromLanguageTags(Arrays.asList("zh-TW", "en-US")));
        assertEquals("zh", LocaleHelper.resolvePrimaryLanguage(Locale.forLanguageTag("zh-Hant-HK")));
    }

    @Test
    public void englishAndNonChinesePrimaryNeverFallThroughToSecondaryChinese() {
        assertEquals("en", LocaleHelper.resolvePrimaryLanguageTag("en"));
        assertEquals("en", LocaleHelper.resolvePrimaryLanguageTag("en-US"));
        assertEquals("en", LocaleHelper.resolveFromLanguageTags(Arrays.asList("en-US", "zh-CN")));
        assertEquals("en", LocaleHelper.resolveFromLanguageTags(Arrays.asList("en-GB", "zh-Hans-CN")));
        assertEquals("en", LocaleHelper.resolveFromLanguageTags(Arrays.asList("ja-JP", "zh-TW")));
        assertEquals("en", LocaleHelper.resolveFromLanguageTags(Arrays.asList("fr-FR", "zh-CN")));
        assertEquals("en", LocaleHelper.resolveFromLanguageTags(Arrays.asList("ko-KR", "zh")));
        assertEquals("en", LocaleHelper.resolveFromLanguageTags(Collections.emptyList()));
        assertEquals("en", LocaleHelper.resolveFromLanguageTags(null));
        assertEquals("en", LocaleHelper.resolvePrimaryLanguageTag(""));
        assertEquals("en", LocaleHelper.resolvePrimaryLanguageTag(null));
        assertEquals("en", LocaleHelper.resolvePrimaryLanguage(null));
    }

    @Test
    public void targetLocaleUsesSimplifiedChineseOrEnglish() {
        assertEquals(Locale.SIMPLIFIED_CHINESE, LocaleHelper.targetLocale("zh"));
        assertEquals(Locale.ENGLISH, LocaleHelper.targetLocale("en"));
        assertEquals(Locale.ENGLISH, LocaleHelper.targetLocale("ja"));
    }
}
