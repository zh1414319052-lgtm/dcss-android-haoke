package org.develz.crawl;

import android.content.Context;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.system.ErrnoException;
import android.system.Os;
import android.util.Log;
import android.view.ViewGroup;
import android.widget.RelativeLayout;

import org.libsdl.app.SDLActivity;

/*
 * SDLActivity for Dungeon Crawl Stone Soup (Haoke HD Dark-Fantasy Edition)
 */
public class DungeonCrawlStoneSoup extends SDLActivity {

    private DCSSTouchHudOverlay touchHud;
    private DCSSAudioManager audioManager;
    private final Handler hudSyncHandler = new Handler(Looper.getMainLooper());
    private boolean userForcedKeyboard = false;

    public static native String nativeGetHudState();
    public static native int nativeDrainSoundMask();

    private final Runnable hudSyncRunnable = new Runnable() {
        @Override
        public void run() {
            syncHudFromNative();
            hudSyncHandler.postDelayed(this, 140);
        }
    };

    private final Runnable soundPollRunnable = new Runnable() {
        @Override
        public void run() {
            pollSoundEvents();
            hudSyncHandler.postDelayed(this, 35);
        }
    };

    @Override
    protected void attachBaseContext(Context newBase) {
        super.attachBaseContext(LocaleHelper.wrap(newBase));
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        String sysLang = LocaleHelper.resolveSystemLanguage();
        try {
            Os.setenv("DCSS_SYSTEM_LANG", sysLang, true);
        } catch (ErrnoException e) {
            Log.w(DCSSLauncher.TAG, "Failed to set DCSS_SYSTEM_LANG: " + e.getMessage());
        }
        super.onCreate(savedInstanceState);

        audioManager = new DCSSAudioManager(this);

        if (mLayout != null) {
            touchHud = new DCSSTouchHudOverlay(this, new DCSSTouchHudOverlay.HudActionListener() {
                @Override
                public void onToggleKeyboard() {
                    userForcedKeyboard = !userForcedKeyboard;
                    SDLActivity.jniKeyboardControl(userForcedKeyboard ? 1 : 0);
                    syncHudFromNative();
                }

                @Override
                public void onToggleSound() {
                    if (audioManager != null) {
                        audioManager.toggleSoundEnabled();
                    }
                    syncHudFromNative();
                }

                @Override
                public void onUiClick() {
                    if (audioManager != null) {
                        audioManager.playUiClick();
                    }
                }
            });
            RelativeLayout.LayoutParams lp = new RelativeLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.MATCH_PARENT);
            touchHud.setLayoutParams(lp);
            mLayout.addView(touchHud);
        }
        // Keep legacy bulky keyboard hidden across ALL screens unless user explicitly opens it
        SDLActivity.jniKeyboardControl(0);
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (!userForcedKeyboard) {
            SDLActivity.jniKeyboardControl(0);
        }
        if (audioManager != null) {
            audioManager.onResume();
        }
        hudSyncHandler.removeCallbacks(hudSyncRunnable);
        hudSyncHandler.removeCallbacks(soundPollRunnable);
        hudSyncHandler.postDelayed(hudSyncRunnable, 300);
        hudSyncHandler.postDelayed(soundPollRunnable, 300);
    }

    @Override
    protected void onPause() {
        hudSyncHandler.removeCallbacks(hudSyncRunnable);
        hudSyncHandler.removeCallbacks(soundPollRunnable);
        if (audioManager != null) {
            audioManager.onPause();
        }
        super.onPause();
    }

    @Override
    protected void onDestroy() {
        hudSyncHandler.removeCallbacks(hudSyncRunnable);
        hudSyncHandler.removeCallbacks(soundPollRunnable);
        if (audioManager != null) {
            audioManager.release();
            audioManager = null;
        }
        super.onDestroy();
    }

    private void pollSoundEvents() {
        if (audioManager == null) return;
        int mask;
        try {
            mask = nativeDrainSoundMask();
        } catch (UnsatisfiedLinkError e) {
            return;
        }
        if (mask != 0) {
            audioManager.playMask(mask);
        }
    }

    private void syncHudFromNative() {
        if (touchHud == null) return;

        // Enforce default hidden legacy keyboard even when SDL tries to auto-show it on naming screens
        if (!userForcedKeyboard && SDLActivity.mScreenKeyboardShown) {
            SDLActivity.jniKeyboardControl(0);
        }

        String raw;
        try {
            raw = nativeGetHudState();
        } catch (UnsatisfiedLinkError e) {
            return;
        }
        if (raw == null || raw.isEmpty()) return;

        String[] parts = raw.split("\\|", -1);
        if (parts.length < 7) return;

        boolean inDungeon = "1".equals(parts[0]);
        int hp = parseIntSafe(parts[1], 1);
        int hpMax = parseIntSafe(parts[2], 1);
        int mp = parseIntSafe(parts[3], 0);
        int mpMax = parseIntSafe(parts[4], 0);
        String place = parts[6];
        String weapon = parts.length >= 8 ? parts[7] : "";
        int ac = parts.length >= 10 ? parseIntSafe(parts[9], 0) : 0;
        int ev = parts.length >= 11 ? parseIntSafe(parts[10], 0) : 0;
        int sh = parts.length >= 12 ? parseIntSafe(parts[11], 0) : 0;
        String interactKey = parts.length >= 13 ? parts[12] : "";
        String interactLabel = parts.length >= 14 ? parts[13] : "";
        boolean popupOpen = parts.length >= 15 && "1".equals(parts[14]);

        boolean sfxOn = audioManager == null || audioManager.isSoundEnabled();
        if (audioManager != null) {
            audioManager.setInDungeon(inDungeon);
        }
        touchHud.updateState(inDungeon, popupOpen, hp, hpMax, mp, mpMax, ac, ev, sh,
                place, weapon, userForcedKeyboard, sfxOn, interactKey, interactLabel);
    }

    private static int parseIntSafe(String s, int fallback) {
        try {
            return Integer.parseInt(s);
        } catch (NumberFormatException e) {
            return fallback;
        }
    }

    @Override
    protected String[] getLibraries() {
        return new String[] {
                "c++_shared",
                "SDL2",
                "SDL2_image",
                "mikmod",
                "smpeg2",
                "SDL2_mixer",
                "pcre",
                "sqlite",
                "lua",
                "zlib",
                "main"
        };
    }

}
