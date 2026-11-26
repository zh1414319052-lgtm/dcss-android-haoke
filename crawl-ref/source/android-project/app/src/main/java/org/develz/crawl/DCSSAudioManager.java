package org.develz.crawl;

import android.content.Context;
import android.content.SharedPreferences;
import android.media.AudioAttributes;
import android.media.MediaPlayer;
import android.media.SoundPool;
import android.util.Log;

import java.util.Random;

/**
 * Low-latency dark-fantasy SFX & dungeon ambience audio engine.
 * Uses Android SoundPool for crisp zero-lag combat/UI SFX with subtle pitch variation
 * and MediaPlayer for seamless looping subterranean dungeon ambience.
 */
public class DCSSAudioManager {

    public static final int BIT_SWORD_HIT   = 1 << 0;
    public static final int BIT_SWORD_CRIT  = 1 << 1;
    public static final int BIT_PLAYER_HURT = 1 << 2;
    public static final int BIT_BLOCK_MISS  = 1 << 3;
    public static final int BIT_SPELL_CAST  = 1 << 4;
    public static final int BIT_STEP        = 1 << 5;
    public static final int BIT_PICKUP      = 1 << 6;
    public static final int BIT_POTION      = 1 << 7;
    public static final int BIT_LEVEL_UP    = 1 << 8;

    private static final String PREF_NAME = "dcss_haoke_audio";
    private static final String KEY_ENABLED = "sound_enabled";

    private final Context appContext;
    private final SharedPreferences prefs;
    private final Random rng = new Random();

    private SoundPool soundPool;
    private MediaPlayer ambiencePlayer;
    private boolean soundEnabled;
    private boolean inDungeon = false;
    private boolean resumed = false;

    private int idSwordHit;
    private int idSwordCrit;
    private int idPlayerHurt;
    private int idBlockMiss;
    private int idSpellCast;
    private int idStep;
    private int idPickup;
    private int idPotion;
    private int idLevelUp;
    private int idUiClick;

    public DCSSAudioManager(Context context) {
        this.appContext = context.getApplicationContext();
        this.prefs = appContext.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE);
        this.soundEnabled = prefs.getBoolean(KEY_ENABLED, true);
        initSoundPool();
    }

    private void initSoundPool() {
        try {
            AudioAttributes attrs = new AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_GAME)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build();
            soundPool = new SoundPool.Builder()
                    .setMaxStreams(6)
                    .setAudioAttributes(attrs)
                    .build();

            idSwordHit   = soundPool.load(appContext, R.raw.sfx_sword_hit, 1);
            idSwordCrit  = soundPool.load(appContext, R.raw.sfx_sword_crit, 1);
            idPlayerHurt = soundPool.load(appContext, R.raw.sfx_player_hurt, 1);
            idBlockMiss  = soundPool.load(appContext, R.raw.sfx_block_miss, 1);
            idSpellCast  = soundPool.load(appContext, R.raw.sfx_spell_cast, 1);
            idStep       = soundPool.load(appContext, R.raw.sfx_step, 1);
            idPickup     = soundPool.load(appContext, R.raw.sfx_pickup, 1);
            idPotion     = soundPool.load(appContext, R.raw.sfx_potion, 1);
            idLevelUp    = soundPool.load(appContext, R.raw.sfx_level_up, 1);
            idUiClick    = soundPool.load(appContext, R.raw.sfx_ui_click, 1);
        } catch (Exception e) {
            Log.w(DCSSLauncher.TAG, "SoundPool init failed: " + e.getMessage());
        }
    }

    public boolean isSoundEnabled() {
        return soundEnabled;
    }

    public boolean toggleSoundEnabled() {
        soundEnabled = !soundEnabled;
        prefs.edit().putBoolean(KEY_ENABLED, soundEnabled).apply();
        updateAmbiencePlayback();
        if (soundEnabled) {
            playUiClick();
        }
        return soundEnabled;
    }

    public void setInDungeon(boolean inDungeon) {
        if (this.inDungeon != inDungeon) {
            this.inDungeon = inDungeon;
            updateAmbiencePlayback();
        }
    }

    public void onResume() {
        resumed = true;
        updateAmbiencePlayback();
    }

    public void onPause() {
        resumed = false;
        pauseAmbience();
    }

    public void release() {
        pauseAmbience();
        if (ambiencePlayer != null) {
            try {
                ambiencePlayer.release();
            } catch (Exception ignored) {
            }
            ambiencePlayer = null;
        }
        if (soundPool != null) {
            try {
                soundPool.release();
            } catch (Exception ignored) {
            }
            soundPool = null;
        }
    }

    public void playUiClick() {
        play(idUiClick, 0.55f, 0.96f, 1.04f);
    }

    public void playMask(int mask) {
        if (!soundEnabled || mask == 0) return;
        if ((mask & BIT_LEVEL_UP) != 0)        play(idLevelUp, 0.88f, 1.0f, 1.0f);
        if ((mask & BIT_SWORD_CRIT) != 0)      play(idSwordCrit, 0.85f, 0.96f, 1.06f);
        else if ((mask & BIT_SWORD_HIT) != 0)  play(idSwordHit, 0.78f, 0.93f, 1.07f);
        if ((mask & BIT_PLAYER_HURT) != 0)     play(idPlayerHurt, 0.80f, 0.94f, 1.04f);
        if ((mask & BIT_BLOCK_MISS) != 0)      play(idBlockMiss, 0.65f, 0.95f, 1.08f);
        if ((mask & BIT_SPELL_CAST) != 0)      play(idSpellCast, 0.72f, 0.95f, 1.06f);
        if ((mask & BIT_POTION) != 0)          play(idPotion, 0.72f, 0.98f, 1.03f);
        if ((mask & BIT_PICKUP) != 0)          play(idPickup, 0.68f, 0.96f, 1.06f);
        if ((mask & BIT_STEP) != 0 && (mask & (BIT_SWORD_HIT | BIT_SWORD_CRIT)) == 0) {
            play(idStep, 0.36f, 0.90f, 1.12f);
        }
    }

    private void play(int soundId, float vol, float minRate, float maxRate) {
        if (!soundEnabled || soundPool == null || soundId <= 0) return;
        float rate = minRate + rng.nextFloat() * (maxRate - minRate);
        try {
            soundPool.play(soundId, vol, vol, 1, 0, rate);
        } catch (Exception ignored) {
        }
    }

    private void updateAmbiencePlayback() {
        if (soundEnabled && resumed && inDungeon) {
            startAmbience();
        } else {
            pauseAmbience();
        }
    }

    private void startAmbience() {
        try {
            if (ambiencePlayer == null) {
                ambiencePlayer = MediaPlayer.create(appContext, R.raw.sfx_dungeon_ambience);
                if (ambiencePlayer != null) {
                    ambiencePlayer.setLooping(true);
                    ambiencePlayer.setVolume(0.28f, 0.28f);
                }
            }
            if (ambiencePlayer != null && !ambiencePlayer.isPlaying()) {
                ambiencePlayer.start();
            }
        } catch (Exception e) {
            Log.w(DCSSLauncher.TAG, "Ambience start failed: " + e.getMessage());
        }
    }

    private void pauseAmbience() {
        if (ambiencePlayer != null) {
            try {
                if (ambiencePlayer.isPlaying()) {
                    ambiencePlayer.pause();
                }
            } catch (Exception ignored) {
            }
        }
    }
}
