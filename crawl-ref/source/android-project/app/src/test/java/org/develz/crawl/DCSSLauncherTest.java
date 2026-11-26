package org.develz.crawl;

import org.junit.Test;

import static org.junit.Assert.assertEquals;

public class DCSSLauncherTest {

    @Test
    public void clampKeyboardSizeHandlesBlankAndInvalidInputs() {
        assertEquals(40, DCSSLauncher.clampKeyboardSizeDp(null, 40));
        assertEquals(40, DCSSLauncher.clampKeyboardSizeDp("", 40));
        assertEquals(40, DCSSLauncher.clampKeyboardSizeDp("   ", 40));
        assertEquals(40, DCSSLauncher.clampKeyboardSizeDp("abc", 40));
        assertEquals(40, DCSSLauncher.clampKeyboardSizeDp("999999999999", 40));
    }

    @Test
    public void clampKeyboardSizeEnforcesSafeBounds() {
        assertEquals(DCSSLauncher.MIN_KEYBOARD_SIZE_DP, DCSSLauncher.clampKeyboardSizeDp("0", 40));
        assertEquals(DCSSLauncher.MIN_KEYBOARD_SIZE_DP, DCSSLauncher.clampKeyboardSizeDp("10", 40));
        assertEquals(20, DCSSLauncher.clampKeyboardSizeDp("20", 40));
        assertEquals(48, DCSSLauncher.clampKeyboardSizeDp("48", 40));
        assertEquals(80, DCSSLauncher.clampKeyboardSizeDp("80", 40));
        assertEquals(DCSSLauncher.MAX_KEYBOARD_SIZE_DP, DCSSLauncher.clampKeyboardSizeDp("150", 40));
    }
}
