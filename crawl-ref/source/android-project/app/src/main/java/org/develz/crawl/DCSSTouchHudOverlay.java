package org.develz.crawl;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.LinearGradient;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.RadialGradient;
import android.graphics.RectF;
import android.graphics.Shader;
import android.graphics.Typeface;
import android.os.Handler;
import android.os.Looper;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.View;

import org.libsdl.app.SDLActivity;

/**
 * Full-screen dark-fantasy touch HUD overlay for both Dungeon and Menu/Naming screens.
 * Supports responsive Portrait & Landscape layouts, eliminates the legacy terminal keyboard
 * by default, and routes all map touches cleanly through to SDLSurface.
 */
public class DCSSTouchHudOverlay extends View {

    public interface HudActionListener {
        void onToggleKeyboard();
        void onToggleSound();
        void onUiClick();
    }

    private final HudActionListener listener;
    private final Handler repeatHandler = new Handler(Looper.getMainLooper());
    private final float dp;

    // Live state synced from native engine
    private boolean inDungeon = false;
    private boolean popupOpen = false;
    private boolean keyboardExpanded = false;
    private boolean soundEnabled = true;
    private boolean isZh = true;
    private int hp = 20;
    private int hpMax = 20;
    private int mp = 0;
    private int mpMax = 0;
    private int ac = 0;
    private int ev = 0;
    private int sh = 0;
    private String placeText = "地牢 1F";
    private String weaponText = "";
    private String interactKey = "";
    private String interactLabel = "";

    // Bespoke art bitmaps
    private final Bitmap bmpAvatar;
    private final Bitmap[] slotBitmaps = new Bitmap[5];

    // Dungeon layout rects
    private final RectF avatarRect = new RectF();
    private final RectF barPanelRect = new RectF();
    private final RectF floorBadgeRect = new RectF();
    private final RectF statsStripRect = new RectF();
    private final RectF mapBtnRect = new RectF();
    private final RectF soundBtnRect = new RectF();
    private final RectF dpadRect = new RectF();
    private final RectF btnPickupRect = new RectF();
    private final RectF btnExploreRect = new RectF();
    private final RectF btnRestRect = new RectF();
    private final RectF interactBarRect = new RectF();
    private final RectF[] slotRects = new RectF[5];
    private final RectF[] utilRects = new RectF[4]; // Skills, Help, Keyboard, Esc
    private final RectF topKbToggleRect = new RectF();

    // Non-dungeon (Menu / Character Creation / Naming) bottom dark-gold bar rects
    private final RectF menuBarBgRect = new RectF();
    private final RectF[] menuBtnRects = new RectF[4]; // Esc, Random(*), Keyboard, Confirm(Enter)

    // Slim bottom helper strip shown ONLY when an in-dungeon popup/menu is open (zero overlap!)
    private final RectF popupBarBgRect = new RectF();
    private final RectF[] popupBtnRects = new RectF[4]; // Esc, PageUp(<), PageDown(>), Keyboard

    // Touch tracking
    private int dpadPointerId = -1;
    private int activeDir = -1; // 0..7 = 8 dirs clockwise from E, 8 = center wait
    private int pressedControl = -1;
    // Control IDs:
    // 10=explore, 11=rest, 12=map, 20..24=slots, 30..33=utils, 40=topKb, 50..53=menuBtns

    private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint strokePaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint textPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint shadowTextPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Path tmpPath = new Path();

    // 8 screen directions aligned 45 deg to the 2.5D Isometric dungeon camera:
    // Pushing screen UP walks straight screen-UP (world NW 'y'), RIGHT walks screen-RIGHT (world NE 'u'), etc.
    private static final String[] DIR_CHARS = {
            "u", // 0: Screen E  -> World NE (+1, -1)
            "l", // 1: Screen SE -> World E  (+1,  0)
            "n", // 2: Screen S  -> World SE (+1, +1)
            "j", // 3: Screen SW -> World S  ( 0, +1)
            "b", // 4: Screen W  -> World SW (-1, +1)
            "h", // 5: Screen NW -> World W  (-1,  0)
            "y", // 6: Screen N  -> World NW (-1, -1)
            "k"  // 7: Screen NE -> World N  ( 0, -1)
    };

    private final Runnable dpadRepeatRunnable = new Runnable() {
        @Override
        public void run() {
            if (dpadPointerId != -1 && activeDir >= 0 && activeDir < 8) {
                sendChar(DIR_CHARS[activeDir]);
                repeatHandler.postDelayed(this, 165);
            }
        }
    };

    public DCSSTouchHudOverlay(Context context, HudActionListener listener) {
        super(context);
        this.listener = listener;
        this.dp = context.getResources().getDisplayMetrics().density;
        this.isZh = "zh".equals(LocaleHelper.resolveSystemLanguage());

        bmpAvatar = BitmapFactory.decodeResource(context.getResources(), R.drawable.hud_hero_avatar);
        slotBitmaps[0] = BitmapFactory.decodeResource(context.getResources(), R.drawable.hud_ic_sword);
        slotBitmaps[1] = BitmapFactory.decodeResource(context.getResources(), R.drawable.hud_ic_shield);
        slotBitmaps[2] = BitmapFactory.decodeResource(context.getResources(), R.drawable.hud_ic_potion);
        slotBitmaps[3] = BitmapFactory.decodeResource(context.getResources(), R.drawable.hud_ic_scroll);
        slotBitmaps[4] = BitmapFactory.decodeResource(context.getResources(), R.drawable.hud_ic_bag);

        for (int i = 0; i < 5; i++) slotRects[i] = new RectF();
        for (int i = 0; i < 4; i++) utilRects[i] = new RectF();
        for (int i = 0; i < 4; i++) menuBtnRects[i] = new RectF();
        for (int i = 0; i < 4; i++) popupBtnRects[i] = new RectF();

        strokePaint.setStyle(Paint.Style.STROKE);
        textPaint.setTypeface(Typeface.DEFAULT_BOLD);
        textPaint.setTextAlign(Paint.Align.CENTER);
        shadowTextPaint.setTypeface(Typeface.DEFAULT_BOLD);
        shadowTextPaint.setTextAlign(Paint.Align.CENTER);
        shadowTextPaint.setStyle(Paint.Style.STROKE);
        shadowTextPaint.setColor(Color.argb(225, 10, 8, 6));
    }

    public void updateState(boolean inDungeon, boolean popupOpen, int hp, int hpMax, int mp, int mpMax,
                            int ac, int ev, int sh, String place, String weapon,
                            boolean keyboardExpanded, boolean soundEnabled,
                            String interactKey, String interactLabel) {
        String safePlace = (place != null && !place.isEmpty()) ? place : (isZh ? "地牢 1F" : "Dungeon 1F");
        String safeWeapon = (weapon != null) ? weapon : "";
        String safeIKey = (interactKey != null) ? interactKey : "";
        String safeILabel = (interactLabel != null) ? interactLabel : "";
        boolean changed = (this.inDungeon != inDungeon)
                || (this.popupOpen != popupOpen)
                || (this.hp != hp) || (this.hpMax != hpMax)
                || (this.mp != mp) || (this.mpMax != mpMax)
                || (this.ac != ac) || (this.ev != ev) || (this.sh != sh)
                || (this.keyboardExpanded != keyboardExpanded)
                || (this.soundEnabled != soundEnabled)
                || !this.placeText.equals(safePlace)
                || !this.weaponText.equals(safeWeapon)
                || !this.interactKey.equals(safeIKey)
                || !this.interactLabel.equals(safeILabel);
        this.inDungeon = inDungeon;
        this.popupOpen = popupOpen;
        this.hp = hp;
        this.hpMax = Math.max(1, hpMax);
        this.mp = mp;
        this.mpMax = Math.max(0, mpMax);
        this.ac = ac;
        this.ev = ev;
        this.sh = sh;
        this.placeText = safePlace;
        this.weaponText = safeWeapon;
        this.keyboardExpanded = keyboardExpanded;
        this.soundEnabled = soundEnabled;
        this.interactKey = safeIKey;
        this.interactLabel = safeILabel;
        if (changed) {
            if (popupOpen && dpadPointerId != -1) {
                dpadPointerId = -1;
                activeDir = -1;
                repeatHandler.removeCallbacks(dpadRepeatRunnable);
            }
            invalidate();
        }
    }

    @Override
    protected void onSizeChanged(int w, int h, int oldw, int oldh) {
        super.onSizeChanged(w, h, oldw, oldh);
        computeLayout(w, h);
    }

    private void computeLayout(int w, int h) {
        if (w <= 0 || h <= 0) return;
        final boolean isPortrait = h > w;
        final float margin = 10f * dp;
        final float shortSide = Math.min(w, h);
        final float scale = Math.max(0.78f, Math.min(1.06f, shortSide / (380f * dp)));

        // --- Compact Top-left hero status card (~15% slimmer to maximize 2.5D dungeon viewport) ---
        float avatarSize = (isPortrait ? 46f : 48f) * dp * scale;
        avatarRect.set(margin, margin, margin + avatarSize, margin + avatarSize);

        float panelLeft = avatarRect.right - 8f * dp * scale;
        float panelW = (isPortrait ? 136f : 138f) * dp * scale;
        float panelH = 36f * dp * scale;
        float panelTop = avatarRect.top + 3f * dp * scale;
        barPanelRect.set(panelLeft, panelTop, panelLeft + panelW, panelTop + panelH);

        float badgeW = 54f * dp * scale;
        float badgeH = 16.5f * dp * scale;
        float badgeCx = avatarRect.centerX();
        float badgeTop = avatarRect.bottom - 5f * dp * scale;
        floorBadgeRect.set(badgeCx - badgeW * 0.5f, badgeTop, badgeCx + badgeW * 0.5f, badgeTop + badgeH);

        float stripLeft = floorBadgeRect.right + 5f * dp * scale;
        float stripTop = barPanelRect.bottom + 2.5f * dp * scale;
        float stripW = Math.max(118f * dp * scale, barPanelRect.right - stripLeft + 20f * dp * scale);
        float stripH = 16.5f * dp * scale;
        statsStripRect.set(stripLeft, stripTop, Math.min(w - margin - 56f * dp, stripLeft + stripW), stripTop + stripH);

        // Compact top-right map & sound plaques
        float mapW = 54f * dp * scale;
        float mapH = 23f * dp * scale;
        mapBtnRect.set(w - margin - mapW, margin + 2f * dp, w - margin, margin + 2f * dp + mapH);
        soundBtnRect.set(w - margin - mapW, mapBtnRect.bottom + 5f * dp, w - margin, mapBtnRect.bottom + 5f * dp + mapH);

        float kbW = 72f * dp * scale;
        float kbH = 26f * dp * scale;
        topKbToggleRect.set(w - margin - kbW, margin + 2f * dp, w - margin, margin + 2f * dp + kbH);

        // --- Compact Dungeon Bottom Controls (~25% slimmer footprint so 2.5D dungeon breathes freely) ---
        if (isPortrait) {
            // Row 1 (bottom-most): 5 compact 46dp dark-gold quick slots
            float slotGap = 6.5f * dp;
            float maxSlotW = (w - margin * 2f - slotGap * 4f) / 5f;
            float slotSize = Math.min(48f * dp * scale, maxSlotW);
            float totalSlotsW = slotSize * 5f + slotGap * 4f;
            float slotsStartX = (w - totalSlotsW) * 0.5f;
            float slotsBottom = h - margin - 2f * dp;
            for (int i = 0; i < 5; i++) {
                float sx = slotsStartX + i * (slotSize + slotGap);
                slotRects[i].set(sx, slotsBottom - slotSize, sx + slotSize, slotsBottom);
            }

            // Row 2: Left = sleek 92dp compass D-pad; Right = 3 compact 40dp medallions + 2x2 slim plaques
            float row2Bottom = slotRects[0].top - 9f * dp;
            float dpadSize = Math.min(94f * dp * scale, w * 0.27f);
            dpadRect.set(margin + 2f * dp, row2Bottom - dpadSize, margin + 2f * dp + dpadSize, row2Bottom);

            float actGap = 7f * dp;
            float actSize = 41f * dp * scale;
            float restRight = w - margin - 2f * dp;
            btnRestRect.set(restRight - actSize, row2Bottom - actSize, restRight, row2Bottom);
            btnExploreRect.set(btnRestRect.left - actGap - actSize, row2Bottom - actSize,
                    btnRestRect.left - actGap, row2Bottom);
            btnPickupRect.set(btnExploreRect.left - actGap - actSize, row2Bottom - actSize,
                    btnExploreRect.left - actGap, row2Bottom);

            float pillGap = 5f * dp;
            float pillW = 52f * dp * scale;
            float pillH = 22.5f * dp * scale;
            float pillsRight = restRight;
            float pillsLeft = pillsRight - (pillW * 2f + pillGap);
            float pillsRow2Bottom = btnExploreRect.top - 6f * dp;
            float pillsRow1Bottom = pillsRow2Bottom - pillH - pillGap;
            utilRects[0].set(pillsLeft, pillsRow1Bottom - pillH, pillsLeft + pillW, pillsRow1Bottom);
            utilRects[1].set(pillsLeft + pillW + pillGap, pillsRow1Bottom - pillH,
                    pillsRight, pillsRow1Bottom);
            utilRects[2].set(pillsLeft, pillsRow2Bottom - pillH, pillsLeft + pillW, pillsRow2Bottom);
            utilRects[3].set(pillsLeft + pillW + pillGap, pillsRow2Bottom - pillH,
                    pillsRight, pillsRow2Bottom);

            // Compact right-docked contextual gold pill above utility plaques (never blocks screen center!)
            float iBarW = Math.min(114f * dp * scale, pillsRight - pillsLeft + 6f * dp);
            float iBarH = 24f * dp * scale;
            float iBarBottom = utilRects[0].top - 6f * dp;
            interactBarRect.set(pillsRight - iBarW, iBarBottom - iBarH, pillsRight, iBarBottom);
        } else {
            // Landscape: sleek compact corner controls
            float dpadSize = 94f * dp * scale;
            float dpadLeft = margin + 4f * dp;
            float dpadBottom = h - margin - 2f * dp;
            dpadRect.set(dpadLeft, dpadBottom - dpadSize, dpadLeft + dpadSize, dpadBottom);

            float actSize = 40f * dp * scale;
            float actGap = 7f * dp * scale;
            float actBottom = h - margin - 4f * dp;
            float pickupLeft = dpadRect.right + 8f * dp * scale;
            btnPickupRect.set(pickupLeft, actBottom - actSize, pickupLeft + actSize, actBottom);
            float exploreLeft = btnPickupRect.right + actGap;
            btnExploreRect.set(exploreLeft, actBottom - actSize, exploreLeft + actSize, actBottom);
            float restLeft = btnExploreRect.right + actGap;
            btnRestRect.set(restLeft, actBottom - actSize, restLeft + actSize, actBottom);

            float slotSize = 46f * dp * scale;
            float slotGap = 6.5f * dp * scale;
            float maxRightWidth = w - (btnRestRect.right + 12f * dp);
            if (slotSize * 5 + slotGap * 4 > maxRightWidth && maxRightWidth > 140f * dp) {
                slotSize = (maxRightWidth - slotGap * 4) / 5f;
            }
            float totalSlotsW = slotSize * 5 + slotGap * 4;
            float slotsStartX = w - margin - totalSlotsW;
            float slotsBottom = h - margin - 2f * dp;
            for (int i = 0; i < 5; i++) {
                float sx = slotsStartX + i * (slotSize + slotGap);
                slotRects[i].set(sx, slotsBottom - slotSize, sx + slotSize, slotsBottom);
            }

            float pillW = 50f * dp * scale;
            float pillH = 22.5f * dp * scale;
            float pillGap = 5f * dp * scale;
            float pillsW = pillW * 4 + pillGap * 3;
            float pillsStartX = w - margin - pillsW;
            float pillsBottom = slotRects[0].top - 6f * dp * scale;
            for (int i = 0; i < 4; i++) {
                float px = pillsStartX + i * (pillW + pillGap);
                utilRects[i].set(px, pillsBottom - pillH, px + pillW, pillsBottom);
            }

            // Compact right-docked contextual pill above top-right Sound or bottom-right Utility plaques
            float iBarW = 108f * dp * scale;
            float iBarH = 24f * dp * scale;
            float iBarBottom = utilRects[0].top - 6f * dp * scale;
            interactBarRect.set(w - margin - iBarW, iBarBottom - iBarH, w - margin, iBarBottom);
        }

        // --- Non-dungeon Menu / Naming Dark-Gold Touch Bar (bottom centered) ---
        float barMaxW = Math.min(w - margin * 2f, 400f * dp);
        float barH = 44f * dp;
        float barLeft = (w - barMaxW) * 0.5f;
        float barBottom = h - margin - 4f * dp;
        menuBarBgRect.set(barLeft, barBottom - barH, barLeft + barMaxW, barBottom);

        float btnGap = 6f * dp;
        float innerPad = 6f * dp;
        float usableW = barMaxW - innerPad * 2f - btnGap * 3f;
        float[] weights = {0.85f, 0.95f, 1.05f, 1.15f};
        float sumW = 4.0f;
        float curX = menuBarBgRect.left + innerPad;
        float btnTop = menuBarBgRect.top + 5f * dp;
        float btnBot = menuBarBgRect.bottom - 5f * dp;
        for (int i = 0; i < 4; i++) {
            float bw = usableW * (weights[i] / sumW);
            menuBtnRects[i].set(curX, btnTop, curX + bw, btnBot);
            curX += bw + btnGap;
        }

        // --- Ultra-slim 34dp Popup Bottom Strip (only visible when an in-dungeon popup/menu is open) ---
        float pBarW = Math.min(w - margin * 2f, 320f * dp);
        float pBarH = 34f * dp;
        float pBarLeft = (w - pBarW) * 0.5f;
        float pBarBot = h - margin - 2f * dp;
        popupBarBgRect.set(pBarLeft, pBarBot - pBarH, pBarLeft + pBarW, pBarBot);
        float pGap = 6f * dp;
        float pPad = 5f * dp;
        float pBtnW = (pBarW - pPad * 2f - pGap * 3f) * 0.25f;
        float pTop = popupBarBgRect.top + 4f * dp;
        float pBot = popupBarBgRect.bottom - 4f * dp;
        for (int i = 0; i < 4; i++) {
            float bx = popupBarBgRect.left + pPad + i * (pBtnW + pGap);
            popupBtnRects[i].set(bx, pTop, bx + pBtnW, pBot);
        }
    }

    // Micro-icon IDs for beveled wrought-iron utility plaques
    private static final int ICON_NONE = 0;
    private static final int ICON_MAP = 1;
    private static final int ICON_SOUND_ON = 2;
    private static final int ICON_SOUND_MUTE = 3;
    private static final int ICON_SKILLS = 4;
    private static final int ICON_HELP = 5;
    private static final int ICON_KEYS = 6;
    private static final int ICON_BACK = 7;

    @Override
    protected void onDraw(Canvas canvas) {
        if (keyboardExpanded) {
            if (inDungeon) {
                drawTopLeftHeroCard(canvas);
            }
            drawPlaqueButton(canvas, topKbToggleRect, isZh ? "收起键盘" : "Hide Keys",
                    ICON_KEYS, pressedControl == 40, true);
            return;
        }

        if (!inDungeon) {
            drawMenuActionBar(canvas);
            return;
        }

        // When any in-dungeon popup/menu (Inventory, Skills, Known Items, Help, Drop, Shop) is open,
        // auto-hide ALL combat D-pad / quick slots / contextual pills so the popup is 100% unobstructed!
        if (popupOpen) {
            if (getHeight() > getWidth()) {
                drawTopLeftHeroCard(canvas);
            }
            drawPopupActionBar(canvas);
            return;
        }

        drawTopLeftHeroCard(canvas);
        drawPlaqueButton(canvas, mapBtnRect, isZh ? "地图" : "Map",
                ICON_MAP, pressedControl == 12, false);
        String soundLabel = isZh ? (soundEnabled ? "音效" : "静音") : (soundEnabled ? "SFX" : "Mute");
        drawPlaqueButton(canvas, soundBtnRect, soundLabel,
                soundEnabled ? ICON_SOUND_ON : ICON_SOUND_MUTE, pressedControl == 13, !soundEnabled);
        drawDpad(canvas);
        drawPickupButton(canvas, btnPickupRect, pressedControl == 14, "g".equals(interactKey));
        drawExploreButton(canvas, btnExploreRect, pressedControl == 10);
        drawRestButton(canvas, btnRestRect, pressedControl == 11);

        if (!interactKey.isEmpty() && !interactLabel.isEmpty()) {
            drawInteractBanner(canvas, interactBarRect, interactKey, interactLabel, pressedControl == 15);
        }

        String[] slotLabels = isZh
                ? new String[]{"攻击", "远程", "药水", "卷轴", "背包"}
                : new String[]{"Atk", "Fire", "Pot", "Scr", "Bag"};
        for (int i = 0; i < 5; i++) {
            drawQuickSlot(canvas, slotRects[i], slotBitmaps[i], slotLabels[i], pressedControl == (20 + i));
        }

        String[] utilLabels = isZh
                ? new String[]{"技能", "帮助", "键盘", "返回"}
                : new String[]{"Skill", "Help", "Keys", "Esc"};
        int[] utilIcons = new int[]{ICON_SKILLS, ICON_HELP, ICON_KEYS, ICON_BACK};
        for (int i = 0; i < 4; i++) {
            drawPlaqueButton(canvas, utilRects[i], utilLabels[i], utilIcons[i], pressedControl == (30 + i), false);
        }
    }

    // Build an octagonal chamfered wrought-iron shield/plaque path
    private void buildChamferPath(Path path, RectF r, float c) {
        c = Math.min(c, Math.min(r.width(), r.height()) * 0.35f);
        path.reset();
        path.moveTo(r.left + c, r.top);
        path.lineTo(r.right - c, r.top);
        path.lineTo(r.right, r.top + c);
        path.lineTo(r.right, r.bottom - c);
        path.lineTo(r.right - c, r.bottom);
        path.lineTo(r.left + c, r.bottom);
        path.lineTo(r.left, r.bottom - c);
        path.lineTo(r.left, r.top + c);
        path.close();
    }

    // Draw a hammered antique-gold rivet diamond with dark recess and specular highlight
    private void drawRivet(Canvas canvas, float cx, float cy, float r) {
        paint.setShader(null);
        paint.setColor(Color.argb(230, 32, 22, 10));
        canvas.drawCircle(cx, cy, r + 0.9f * dp, paint);
        tmpPath.reset();
        tmpPath.moveTo(cx, cy - r);
        tmpPath.lineTo(cx + r, cy);
        tmpPath.lineTo(cx, cy + r);
        tmpPath.lineTo(cx - r, cy);
        tmpPath.close();
        paint.setColor(Color.rgb(246, 214, 134));
        canvas.drawPath(tmpPath, paint);
        paint.setColor(Color.argb(210, 255, 248, 212));
        canvas.drawCircle(cx - r * 0.25f, cy - r * 0.25f, r * 0.32f, paint);
    }

    // Draw a 3A dark-fantasy beveled wrought-iron & bronze-gold plaque
    private void drawBeveledPlaque(Canvas canvas, RectF rect, float chamfer,
                                   boolean pressed, boolean primary, boolean drawRivets) {
        // Soft drop shadow
        RectF shadowR = new RectF(rect.left, rect.top + 2f * dp, rect.right, rect.bottom + 2.5f * dp);
        buildChamferPath(tmpPath, shadowR, chamfer);
        paint.setShader(null);
        paint.setColor(Color.argb(150, 2, 4, 8));
        canvas.drawPath(tmpPath, paint);

        // Main obsidian-slate or hammered-gold body (reset alpha=255 before setShader!)
        buildChamferPath(tmpPath, rect, chamfer);
        paint.setAlpha(255);
        if (primary) {
            paint.setShader(new LinearGradient(rect.left, rect.top, rect.left, rect.bottom,
                    pressed ? Color.rgb(228, 178, 82) : Color.rgb(188, 136, 48),
                    pressed ? Color.rgb(142, 92, 26) : Color.rgb(94, 58, 16), Shader.TileMode.CLAMP));
        } else {
            paint.setShader(new LinearGradient(rect.left, rect.top, rect.left, rect.bottom,
                    pressed ? Color.argb(242, 92, 74, 46) : Color.argb(226, 32, 38, 48),
                    Color.argb(242, 13, 16, 22), Shader.TileMode.CLAMP));
        }
        canvas.drawPath(tmpPath, paint);
        paint.setShader(null);

        // Top metallic specular sheen strip
        canvas.save();
        canvas.clipPath(tmpPath);
        paint.setAlpha(255);
        paint.setShader(new LinearGradient(rect.left, rect.top, rect.left, rect.top + rect.height() * 0.42f,
                primary ? Color.argb(95, 255, 244, 198) : Color.argb(46, 216, 224, 245),
                Color.argb(0, 255, 255, 255), Shader.TileMode.CLAMP));
        canvas.drawRect(rect.left, rect.top, rect.right, rect.top + rect.height() * 0.42f, paint);
        paint.setShader(null);
        canvas.restore();

        // Outer beveled antique-gold rim (reset alpha=255 before setShader so every slot glows uniformly!)
        strokePaint.setAlpha(255);
        strokePaint.setStrokeWidth((primary ? 1.7f : 1.35f) * dp);
        strokePaint.setShader(new LinearGradient(rect.left, rect.top, rect.left, rect.bottom,
                (pressed || primary) ? Color.rgb(255, 232, 152) : Color.rgb(228, 194, 120),
                (pressed || primary) ? Color.rgb(196, 146, 60) : Color.rgb(138, 106, 54), Shader.TileMode.CLAMP));
        canvas.drawPath(tmpPath, strokePaint);
        strokePaint.setShader(null);

        // Fine engraved inner groove
        RectF inner = new RectF(rect.left + 2.2f * dp, rect.top + 2.2f * dp,
                rect.right - 2.2f * dp, rect.bottom - 2.2f * dp);
        buildChamferPath(tmpPath, inner, Math.max(2f * dp, chamfer - 1.5f * dp));
        strokePaint.setStrokeWidth(0.75f * dp);
        strokePaint.setColor(primary ? Color.argb(120, 255, 235, 175) : Color.argb(72, 230, 196, 122));
        canvas.drawPath(tmpPath, strokePaint);
        strokePaint.setAlpha(255);

        if (drawRivets) {
            float off = Math.max(4.5f * dp, chamfer * 0.85f);
            float rr = 1.65f * dp;
            drawRivet(canvas, rect.left + off, rect.top + off, rr);
            drawRivet(canvas, rect.right - off, rect.top + off, rr);
            drawRivet(canvas, rect.left + off, rect.bottom - off, rr);
            drawRivet(canvas, rect.right - off, rect.bottom - off, rr);
        }
    }

    private void drawPopupActionBar(Canvas canvas) {
        drawBeveledPlaque(canvas, popupBarBgRect, 6f * dp, false, false, false);
        String[] labels = isZh
                ? new String[]{"返回", "上页", "下页", "键盘"}
                : new String[]{"Back", "PgUp", "PgDn", "Keys"};
        for (int i = 0; i < 4; i++) {
            drawBeveledPlaque(canvas, popupBtnRects[i], 4.5f * dp, pressedControl == (60 + i), i == 0, false);
            float sz = Math.min(11f * dp, popupBtnRects[i].height() * 0.46f);
            drawCrispText(canvas, labels[i], popupBtnRects[i].centerX(),
                    popupBtnRects[i].centerY() + sz * 0.35f,
                    sz, i == 0 ? Color.rgb(255, 248, 220) : Color.rgb(240, 226, 192));
        }
    }

    private void drawMenuActionBar(Canvas canvas) {
        drawBeveledPlaque(canvas, menuBarBgRect, 9f * dp, false, false, true);

        String[] labels = isZh
                ? new String[]{"返回", "随机", "输入键盘", "确认开始"}
                : new String[]{"Back", "Random", "Keyboard", "Confirm"};
        for (int i = 0; i < 4; i++) {
            boolean primary = (i == 3);
            drawMenuBarButton(canvas, menuBtnRects[i], labels[i], pressedControl == (50 + i), primary);
        }
    }

    private void drawMenuBarButton(Canvas canvas, RectF rect, String label, boolean pressed, boolean primary) {
        drawBeveledPlaque(canvas, rect, 6f * dp, pressed, primary, false);
        float sz = Math.min(13f * dp, rect.height() * 0.42f);
        drawCrispText(canvas, label, rect.centerX(), rect.centerY() + sz * 0.35f,
                sz, primary ? Color.rgb(255, 248, 220) : Color.rgb(242, 228, 194));
    }

    private void drawTopLeftHeroCard(Canvas canvas) {
        // 1. Beveled wrought-iron & bronze status plaque
        drawBeveledPlaque(canvas, barPanelRect, 6.5f * dp, false, false, false);
        // Right-side twin ornamental gold rivets
        drawRivet(canvas, barPanelRect.right - 4.5f * dp, barPanelRect.top + 4.5f * dp, 1.4f * dp);
        drawRivet(canvas, barPanelRect.right - 4.5f * dp, barPanelRect.bottom - 4.5f * dp, 1.4f * dp);

        // HP & MP glassy notched bars inside panel
        float padLeft = 16f * dp;
        float padRight = 10f * dp;
        float barLeft = barPanelRect.left + padLeft + 25f * dp;
        float barRight = barPanelRect.right - padRight;
        float barH = (barPanelRect.height() - 14f * dp) * 0.5f;
        float hpTop = barPanelRect.top + 5f * dp;
        float mpTop = hpTop + barH + 4f * dp;

        boolean lowHp = (hpMax > 0 && hp * 3 <= hpMax);
        drawStatBar(canvas, barPanelRect.left + padLeft, hpTop, barLeft, barRight, barH,
                "HP", hp, hpMax,
                Color.rgb(236, 62, 54), Color.rgb(176, 26, 26), Color.rgb(112, 14, 16),
                Color.rgb(255, 136, 120), lowHp);
        drawStatBar(canvas, barPanelRect.left + padLeft, mpTop, barLeft, barRight, barH,
                "MP", mp, Math.max(1, mpMax),
                Color.rgb(66, 168, 246), Color.rgb(32, 108, 196), Color.rgb(16, 52, 114),
                Color.rgb(130, 208, 255), false);

        // Compact beveled AC/EV/SH + weapon nameplate below HP/MP bars
        if (statsStripRect.width() > 60f * dp) {
            drawBeveledPlaque(canvas, statsStripRect, 4.5f * dp, false, false, false);
            String wpnShort = weaponText.length() > 8 ? weaponText.substring(0, 8) : weaponText;
            String info = isZh
                    ? ("护" + ac + " 闪" + ev + " 盾" + sh + (wpnShort.isEmpty() ? "" : " · " + wpnShort))
                    : ("AC" + ac + " EV" + ev + " SH" + sh + (wpnShort.isEmpty() ? "" : " · " + wpnShort));
            float sz = Math.min(10f * dp, statsStripRect.height() * 0.56f);
            drawCrispText(canvas, info, statsStripRect.centerX(),
                    statsStripRect.centerY() + sz * 0.35f, sz, Color.rgb(238, 222, 182));
        }

        // 2. Hero circular wrought-gold medallion portrait with 4 cardinal studs
        float cx = avatarRect.centerX();
        float cy = avatarRect.centerY();
        float rad = avatarRect.width() * 0.5f;

        // Ambient shadow & faint golden backing ring
        paint.setAlpha(255);
        paint.setShader(new RadialGradient(cx, cy, rad + 4f * dp,
                Color.argb(110, 230, 174, 72), Color.argb(0, 230, 174, 72), Shader.TileMode.CLAMP));
        canvas.drawCircle(cx, cy, rad + 4f * dp, paint);
        paint.setShader(null);

        paint.setColor(Color.argb(225, 12, 14, 20));
        canvas.drawCircle(cx, cy + 1.5f * dp, rad + 1.5f * dp, paint);

        if (bmpAvatar != null) {
            paint.setAlpha(255);
            RectF inner = new RectF(avatarRect.left + 3.2f * dp, avatarRect.top + 3.2f * dp,
                    avatarRect.right - 3.2f * dp, avatarRect.bottom - 3.2f * dp);
            canvas.drawBitmap(bmpAvatar, null, inner, paint);
        }

        // Triple concentric metallic ring
        strokePaint.setAlpha(255);
        strokePaint.setStrokeWidth(3.2f * dp);
        strokePaint.setShader(new LinearGradient(cx, avatarRect.top, cx, avatarRect.bottom,
                Color.rgb(252, 224, 142), Color.rgb(142, 102, 42), Shader.TileMode.CLAMP));
        canvas.drawCircle(cx, cy, rad - 1.6f * dp, strokePaint);
        strokePaint.setShader(null);

        strokePaint.setStrokeWidth(1.0f * dp);
        strokePaint.setColor(Color.rgb(66, 46, 20));
        canvas.drawCircle(cx, cy, rad - 3.6f * dp, strokePaint);
        strokePaint.setColor(Color.argb(145, 255, 240, 186));
        canvas.drawCircle(cx, cy, rad - 0.3f * dp, strokePaint);
        strokePaint.setAlpha(255);

        // 4 cardinal diamond gold studs on the hero medallion
        float studDist = rad - 1.5f * dp;
        float studR = 2.0f * dp;
        drawRivet(canvas, cx, cy - studDist, studR);
        drawRivet(canvas, cx - studDist, cy, studR);
        drawRivet(canvas, cx + studDist, cy, studR);

        // 3. Crested shield floor badge beneath avatar
        float fc = 4.5f * dp;
        tmpPath.reset();
        tmpPath.moveTo(floorBadgeRect.left + fc, floorBadgeRect.top);
        tmpPath.lineTo(floorBadgeRect.right - fc, floorBadgeRect.top);
        tmpPath.lineTo(floorBadgeRect.right, floorBadgeRect.top + fc);
        tmpPath.lineTo(floorBadgeRect.right, floorBadgeRect.bottom - fc);
        tmpPath.lineTo(floorBadgeRect.centerX(), floorBadgeRect.bottom + 3.2f * dp);
        tmpPath.lineTo(floorBadgeRect.left, floorBadgeRect.bottom - fc);
        tmpPath.lineTo(floorBadgeRect.left, floorBadgeRect.top + fc);
        tmpPath.close();

        paint.setShader(new LinearGradient(floorBadgeRect.left, floorBadgeRect.top,
                floorBadgeRect.left, floorBadgeRect.bottom + 3f * dp,
                Color.rgb(52, 42, 28), Color.rgb(18, 16, 14), Shader.TileMode.CLAMP));
        canvas.drawPath(tmpPath, paint);
        paint.setShader(null);

        strokePaint.setStrokeWidth(1.5f * dp);
        strokePaint.setShader(new LinearGradient(floorBadgeRect.left, floorBadgeRect.top,
                floorBadgeRect.left, floorBadgeRect.bottom,
                Color.rgb(246, 214, 134), Color.rgb(154, 114, 52), Shader.TileMode.CLAMP));
        canvas.drawPath(tmpPath, strokePaint);
        strokePaint.setShader(null);

        float badgeFontSize = Math.min(10.8f * dp, floorBadgeRect.height() * 0.60f);
        drawCrispText(canvas, placeText, floorBadgeRect.centerX(),
                floorBadgeRect.centerY() + badgeFontSize * 0.34f, badgeFontSize, Color.rgb(252, 232, 180));
    }

    private void drawStatBar(Canvas canvas, float labelLeft, float top, float barLeft, float barRight,
                             float barH, String label, int val, int maxVal,
                             int topCol, int midCol, int botCol, int labelCol, boolean alertGlow) {
        float labelSize = Math.min(10.8f * dp, barH * 0.80f);
        textPaint.setTextAlign(Paint.Align.LEFT);
        shadowTextPaint.setTextAlign(Paint.Align.LEFT);
        drawCrispText(canvas, label, labelLeft, top + barH * 0.80f, labelSize, labelCol);
        textPaint.setTextAlign(Paint.Align.CENTER);
        shadowTextPaint.setTextAlign(Paint.Align.CENTER);

        RectF bg = new RectF(barLeft, top, barRight, top + barH);
        float rr = 3.2f * dp;
        // Recessed obsidian trough
        paint.setShader(new LinearGradient(barLeft, top, barLeft, top + barH,
                Color.rgb(10, 12, 16), Color.rgb(24, 26, 32), Shader.TileMode.CLAMP));
        canvas.drawRoundRect(bg, rr, rr, paint);
        paint.setShader(null);

        float ratio = Math.max(0f, Math.min(1f, (float) val / (float) Math.max(1, maxVal)));
        if (ratio > 0.01f) {
            RectF fill = new RectF(barLeft + 1.2f, top + 1.2f,
                    barLeft + 1.2f + (barRight - barLeft - 2.4f) * ratio, top + barH - 1.2f);
            paint.setShader(new LinearGradient(fill.left, fill.top, fill.left, fill.bottom,
                    new int[]{topCol, midCol, botCol}, new float[]{0f, 0.55f, 1f}, Shader.TileMode.CLAMP));
            canvas.drawRoundRect(fill, rr * 0.75f, rr * 0.75f, paint);
            paint.setShader(null);

            // Liquid crystal glass specular ribbon across upper 38%
            paint.setShader(new LinearGradient(fill.left, fill.top, fill.left, fill.top + barH * 0.40f,
                    Color.argb(115, 255, 255, 255), Color.argb(12, 255, 255, 255), Shader.TileMode.CLAMP));
            canvas.drawRoundRect(new RectF(fill.left + 1f, fill.top + 0.8f, fill.right - 1f, fill.top + barH * 0.40f),
                    rr * 0.45f, rr * 0.45f, paint);
            paint.setShader(null);
        }

        // Subtle engraved quarter notches along bar length
        strokePaint.setStrokeWidth(0.8f * dp);
        strokePaint.setColor(Color.argb(82, 12, 10, 8));
        float bw = barRight - barLeft;
        for (int q = 1; q <= 3; q++) {
            float nx = barLeft + bw * (q * 0.25f);
            canvas.drawLine(nx, top + 1.5f, nx, top + barH - 1.5f, strokePaint);
        }

        // Bronze-iron outer bezel (pulses bright crimson if HP is critically low)
        strokePaint.setStrokeWidth(alertGlow ? 1.5f * dp : 1.05f * dp);
        strokePaint.setColor(alertGlow ? Color.rgb(255, 92, 76) : Color.argb(215, 178, 144, 86));
        canvas.drawRoundRect(bg, rr, rr, strokePaint);

        String nums = val + "/" + (label.equals("MP") ? mpMax : hpMax);
        float numSize = Math.min(10.2f * dp, barH * 0.78f);
        drawCrispText(canvas, nums, bg.centerX(), top + barH * 0.80f, numSize, Color.WHITE);
    }

    private void drawDpad(Canvas canvas) {
        float cx = dpadRect.centerX();
        float cy = dpadRect.centerY();
        float rad = dpadRect.width() * 0.5f;

        // Soft ambient drop shadow beneath compass
        paint.setShader(null);
        paint.setColor(Color.argb(150, 2, 4, 8));
        canvas.drawCircle(cx, cy + 2.5f * dp, rad + 1.5f * dp, paint);

        // Deep obsidian-slate compass dial
        paint.setAlpha(255);
        paint.setShader(new RadialGradient(cx, cy - rad * 0.2f, rad * 1.15f,
                Color.argb(215, 36, 44, 58), Color.argb(236, 13, 16, 22), Shader.TileMode.CLAMP));
        canvas.drawCircle(cx, cy, rad, paint);
        paint.setShader(null);

        // Active directional golden light sector beam when dragging/pressing
        if (activeDir >= 0 && activeDir < 8) {
            float startDeg = activeDir * 45f - 22.5f;
            paint.setShader(new RadialGradient(cx, cy, rad,
                    Color.argb(120, 255, 208, 96), Color.argb(18, 255, 180, 60), Shader.TileMode.CLAMP));
            canvas.drawArc(new RectF(cx - rad * 0.94f, cy - rad * 0.94f, cx + rad * 0.94f, cy + rad * 0.94f),
                    startDeg, 45f, true, paint);
            paint.setShader(null);
        }

        // 16 antique-bronze compass degree ticks around rim
        strokePaint.setStrokeCap(Paint.Cap.BUTT);
        for (int i = 0; i < 16; i++) {
            double ang = i * (Math.PI / 8.0);
            boolean major = (i % 2 == 0);
            float rIn = rad * (major ? 0.88f : 0.91f);
            float rOut = rad * 0.97f;
            strokePaint.setStrokeWidth((major ? 1.4f : 0.9f) * dp);
            strokePaint.setColor(major ? Color.argb(185, 226, 192, 120) : Color.argb(115, 178, 152, 98));
            canvas.drawLine(
                    cx + (float) Math.cos(ang) * rIn, cy + (float) Math.sin(ang) * rIn,
                    cx + (float) Math.cos(ang) * rOut, cy + (float) Math.sin(ang) * rOut,
                    strokePaint);
        }

        // Outer beveled wrought-gold ring + inner brass ring
        strokePaint.setAlpha(255);
        strokePaint.setStrokeWidth(2.4f * dp);
        strokePaint.setShader(new LinearGradient(cx, dpadRect.top, cx, dpadRect.bottom,
                Color.rgb(242, 210, 134), Color.rgb(138, 102, 46), Shader.TileMode.CLAMP));
        canvas.drawCircle(cx, cy, rad - 1.2f * dp, strokePaint);
        strokePaint.setShader(null);

        strokePaint.setStrokeWidth(1.0f * dp);
        strokePaint.setColor(Color.argb(110, 224, 194, 128));
        canvas.drawCircle(cx, cy, rad * 0.64f, strokePaint);

        // 8 sculpted compass arrowheads (4 cardinal faceted gold spears + 4 diagonal diamonds)
        for (int i = 0; i < 8; i++) {
            boolean cardinal = (i % 2 == 0);
            boolean active = (activeDir == i);
            double ang = i * (Math.PI / 4.0);
            float cosA = (float) Math.cos(ang);
            float sinA = (float) Math.sin(ang);
            float px = -sinA;
            float py = cosA;

            if (cardinal) {
                float dist = rad * 0.77f;
                float tipLen = rad * 0.14f;
                float baseHalf = rad * 0.10f;
                float tx = cx + cosA * (dist + tipLen * 0.65f);
                float ty = cy + sinA * (dist + tipLen * 0.65f);
                float bx = cx + cosA * (dist - tipLen * 0.55f);
                float by = cy + sinA * (dist - tipLen * 0.55f);
                float midX = cx + cosA * (dist - tipLen * 0.25f);
                float midY = cy + sinA * (dist - tipLen * 0.25f);

                // Bright half-facet
                tmpPath.reset();
                tmpPath.moveTo(tx, ty);
                tmpPath.lineTo(bx + px * baseHalf, by + py * baseHalf);
                tmpPath.lineTo(midX, midY);
                tmpPath.close();
                paint.setColor(active ? Color.rgb(255, 240, 158) : Color.rgb(238, 206, 134));
                canvas.drawPath(tmpPath, paint);

                // Shaded half-facet for 3D engraved metal bevel
                tmpPath.reset();
                tmpPath.moveTo(tx, ty);
                tmpPath.lineTo(midX, midY);
                tmpPath.lineTo(bx - px * baseHalf, by - py * baseHalf);
                tmpPath.close();
                paint.setColor(active ? Color.rgb(238, 186, 78) : Color.rgb(174, 138, 72));
                canvas.drawPath(tmpPath, paint);
            } else {
                float dist = rad * 0.76f;
                float dLen = rad * 0.085f;
                float dWid = rad * 0.055f;
                float ccx = cx + cosA * dist;
                float ccy = cy + sinA * dist;
                tmpPath.reset();
                tmpPath.moveTo(ccx + cosA * dLen, ccy + sinA * dLen);
                tmpPath.lineTo(ccx + px * dWid, ccy + py * dWid);
                tmpPath.lineTo(ccx - cosA * dLen * 0.7f, ccy - sinA * dLen * 0.7f);
                tmpPath.lineTo(ccx - px * dWid, ccy - py * dWid);
                tmpPath.close();
                paint.setColor(active ? Color.rgb(255, 232, 140) : Color.argb(175, 204, 172, 110));
                canvas.drawPath(tmpPath, paint);
            }
        }

        // Center sculpted wrought-iron & gold thumb knob
        float knobX = cx;
        float knobY = cy;
        if (activeDir >= 0 && activeDir < 8) {
            double ang = activeDir * (Math.PI / 4.0);
            knobX += (float) Math.cos(ang) * rad * 0.20f;
            knobY += (float) Math.sin(ang) * rad * 0.20f;
        }
        float knobR = rad * 0.30f;
        paint.setColor(Color.argb(165, 2, 3, 6));
        canvas.drawCircle(knobX, knobY + 2f * dp, knobR + 1f * dp, paint);

        paint.setAlpha(255);
        paint.setShader(new RadialGradient(knobX - knobR * 0.25f, knobY - knobR * 0.30f, knobR * 1.25f,
                activeDir == 8 ? Color.rgb(176, 138, 66) : Color.rgb(74, 84, 102),
                Color.rgb(22, 26, 34), Shader.TileMode.CLAMP));
        canvas.drawCircle(knobX, knobY, knobR, paint);
        paint.setShader(null);

        strokePaint.setAlpha(255);
        strokePaint.setStrokeWidth(2.0f * dp);
        strokePaint.setShader(new LinearGradient(knobX, knobY - knobR, knobX, knobY + knobR,
                Color.rgb(250, 220, 140), Color.rgb(142, 106, 48), Shader.TileMode.CLAMP));
        canvas.drawCircle(knobX, knobY, knobR, strokePaint);
        strokePaint.setShader(null);

        // Center antique-gold lozenge emblem on knob
        float er = knobR * 0.34f;
        tmpPath.reset();
        tmpPath.moveTo(knobX, knobY - er);
        tmpPath.lineTo(knobX + er, knobY);
        tmpPath.lineTo(knobX, knobY + er);
        tmpPath.lineTo(knobX - er, knobY);
        tmpPath.close();
        paint.setColor(activeDir == 8 ? Color.rgb(255, 240, 168) : Color.rgb(218, 182, 108));
        canvas.drawPath(tmpPath, paint);
    }

    private void drawCircleMedallionBase(Canvas canvas, RectF rect, boolean pressed) {
        float cx = rect.centerX();
        float cy = rect.centerY();
        float rad = rect.width() * 0.5f * (pressed ? 0.94f : 1.0f);

        // Drop shadow
        paint.setShader(null);
        paint.setColor(Color.argb(150, 2, 4, 8));
        canvas.drawCircle(cx, cy + 2f * dp, rad + 1f * dp, paint);

        // Deep wrought-iron medallion fill
        paint.setAlpha(255);
        paint.setShader(new RadialGradient(cx, cy - rad * 0.3f, rad * 1.2f,
                pressed ? Color.rgb(108, 84, 44) : Color.rgb(44, 52, 66),
                Color.rgb(16, 19, 26), Shader.TileMode.CLAMP));
        canvas.drawCircle(cx, cy, rad, paint);
        paint.setShader(null);

        // Upper glass sheen arc
        paint.setAlpha(255);
        paint.setShader(new LinearGradient(cx, cy - rad, cx, cy,
                Color.argb(55, 240, 244, 255), Color.argb(0, 255, 255, 255), Shader.TileMode.CLAMP));
        canvas.drawArc(new RectF(cx - rad * 0.85f, cy - rad * 0.85f, cx + rad * 0.85f, cy + rad * 0.85f),
                190f, 160f, true, paint);
        paint.setShader(null);

        // Outer beveled antique-gold ring + inner dark-bronze trim
        strokePaint.setAlpha(255);
        strokePaint.setStrokeWidth(2.1f * dp);
        strokePaint.setShader(new LinearGradient(cx, cy - rad, cx, cy + rad,
                pressed ? Color.rgb(255, 232, 148) : Color.rgb(240, 206, 130),
                Color.rgb(138, 102, 46), Shader.TileMode.CLAMP));
        canvas.drawCircle(cx, cy, rad - 1.0f * dp, strokePaint);
        strokePaint.setShader(null);

        strokePaint.setStrokeWidth(0.9f * dp);
        strokePaint.setColor(Color.argb(120, 92, 68, 32));
        canvas.drawCircle(cx, cy, rad - 3.0f * dp, strokePaint);
        strokePaint.setAlpha(255);
    }

    private void drawMedallionCaption(Canvas canvas, RectF rect, String caption) {
        float sz = Math.min(9.2f * dp, rect.width() * 0.19f);
        drawCrispText(canvas, caption, rect.centerX(), rect.bottom - 4.2f * dp, sz, Color.rgb(238, 220, 176));
    }

    private void drawPickupButton(Canvas canvas, RectF rect, boolean pressed, boolean hasLootUnderfoot) {
        if (hasLootUnderfoot) {
            // Soft warm golden beacon halo behind Pickup medallion when standing on loot!
            float cx = rect.centerX();
            float cy = rect.centerY();
            float rad = rect.width() * 0.66f;
            paint.setAlpha(255);
            paint.setShader(new RadialGradient(cx, cy, rad,
                    Color.argb(145, 255, 206, 86), Color.argb(0, 255, 180, 40), Shader.TileMode.CLAMP));
            canvas.drawCircle(cx, cy, rad, paint);
            paint.setShader(null);
        }
        drawCircleMedallionBase(canvas, rect, pressed || hasLootUnderfoot);
        float cx = rect.centerX();
        float cy = rect.centerY() - rect.height() * 0.09f;
        float s = rect.width() * 0.19f;

        // Crisp stylized hand/grasp + loot sparkle icon
        int icCol = hasLootUnderfoot ? Color.rgb(255, 242, 174) : Color.rgb(242, 208, 130);
        paint.setShader(null);
        paint.setColor(icCol);
        strokePaint.setShader(null);
        strokePaint.setColor(icCol);
        strokePaint.setStrokeCap(Paint.Cap.ROUND);
        strokePaint.setStrokeJoin(Paint.Join.ROUND);

        // Loot diamond gleaming above open palm/tray
        tmpPath.reset();
        tmpPath.moveTo(cx, cy - s * 1.12f);
        tmpPath.lineTo(cx + s * 0.62f, cy - s * 0.35f);
        tmpPath.lineTo(cx, cy + s * 0.42f);
        tmpPath.lineTo(cx - s * 0.62f, cy - s * 0.35f);
        tmpPath.close();
        canvas.drawPath(tmpPath, paint);

        // Downward arrow / grasping cradle beneath gem
        strokePaint.setStrokeWidth(2.1f * dp);
        tmpPath.reset();
        tmpPath.moveTo(cx - s * 0.95f, cy + s * 0.45f);
        tmpPath.quadTo(cx, cy + s * 1.15f, cx + s * 0.95f, cy + s * 0.45f);
        canvas.drawPath(tmpPath, strokePaint);

        drawMedallionCaption(canvas, rect, isZh ? "拾取" : "Loot");
    }

    private void drawInteractBanner(Canvas canvas, RectF rect, String key, String label, boolean pressed) {
        // Sleek compact right-docked gold pill (never crowds the 2.5D dungeon viewport)
        drawBeveledPlaque(canvas, rect, 5f * dp, pressed, true, false);

        String glyph = "✦ ";
        if ("g".equals(key)) glyph = "◆ ";
        else if (">".equals(key)) glyph = "▼ ";
        else if ("<".equals(key)) glyph = "▲ ";

        String text = glyph + label.replace(" · ", "·");
        float sz = Math.min(10.2f * dp, rect.height() * 0.44f);
        textPaint.setTextSize(sz);
        float maxW = rect.width() - 10f * dp;
        if (textPaint.measureText(text) > maxW) {
            while (text.length() > 3 && textPaint.measureText(text + "…") > maxW) {
                text = text.substring(0, text.length() - 1);
            }
            text = text + "…";
        }
        drawCrispText(canvas, text, rect.centerX(), rect.centerY() + sz * 0.36f,
                sz, Color.rgb(255, 250, 224));
    }

    private void drawExploreButton(Canvas canvas, RectF rect, boolean pressed) {
        drawCircleMedallionBase(canvas, rect, pressed);
        float cx = rect.centerX();
        float cy = rect.centerY() - rect.height() * 0.08f;
        float s = rect.width() * 0.17f;
        paint.setColor(Color.rgb(242, 208, 130));
        canvas.drawOval(new RectF(cx - s * 1.15f, cy - s * 0.95f, cx - s * 0.18f, cy + s * 0.42f), paint);
        canvas.drawCircle(cx - s * 0.65f, cy + s * 0.76f, s * 0.34f, paint);
        canvas.drawOval(new RectF(cx + s * 0.18f, cy - s * 0.45f, cx + s * 1.15f, cy + s * 0.92f), paint);
        canvas.drawCircle(cx + s * 0.65f, cy + s * 1.22f, s * 0.32f, paint);
        drawMedallionCaption(canvas, rect, isZh ? "探索" : "Auto");
    }

    private void drawRestButton(Canvas canvas, RectF rect, boolean pressed) {
        drawCircleMedallionBase(canvas, rect, pressed);
        float cx = rect.centerX();
        float cy = rect.centerY() - rect.height() * 0.09f;
        float s = rect.width() * 0.19f;

        strokePaint.setStrokeWidth(2.4f * dp);
        strokePaint.setStrokeCap(Paint.Cap.ROUND);
        strokePaint.setColor(Color.rgb(186, 134, 72));
        canvas.drawLine(cx - s * 1.1f, cy + s * 1.05f, cx + s * 1.1f, cy + s * 0.50f, strokePaint);
        canvas.drawLine(cx - s * 1.1f, cy + s * 0.50f, cx + s * 1.1f, cy + s * 1.05f, strokePaint);

        // Warm ember halo behind flame
        paint.setShader(new RadialGradient(cx, cy, s * 1.6f,
                Color.argb(95, 255, 160, 46), Color.argb(0, 255, 140, 30), Shader.TileMode.CLAMP));
        canvas.drawCircle(cx, cy, s * 1.6f, paint);
        paint.setShader(null);

        tmpPath.reset();
        tmpPath.moveTo(cx, cy - s * 1.28f);
        tmpPath.quadTo(cx + s * 1.05f, cy - s * 0.10f, cx + s * 0.62f, cy + s * 0.62f);
        tmpPath.quadTo(cx, cy + s * 0.90f, cx - s * 0.62f, cy + s * 0.62f);
        tmpPath.quadTo(cx - s * 1.05f, cy - s * 0.10f, cx, cy - s * 1.28f);
        tmpPath.close();
        paint.setColor(Color.rgb(255, 164, 46));
        canvas.drawPath(tmpPath, paint);

        tmpPath.reset();
        tmpPath.moveTo(cx, cy - s * 0.68f);
        tmpPath.quadTo(cx + s * 0.48f, cy + s * 0.10f, cx, cy + s * 0.56f);
        tmpPath.quadTo(cx - s * 0.48f, cy + s * 0.10f, cx, cy - s * 0.68f);
        tmpPath.close();
        paint.setColor(Color.rgb(255, 240, 158));
        canvas.drawPath(tmpPath, paint);

        // Tiny floating sparks
        paint.setColor(Color.rgb(255, 224, 132));
        canvas.drawCircle(cx - s * 0.75f, cy - s * 0.85f, 1.3f * dp, paint);
        canvas.drawCircle(cx + s * 0.82f, cy - s * 0.60f, 1.1f * dp, paint);
        drawMedallionCaption(canvas, rect, isZh ? "休息" : "Rest");
    }

    private void drawQuickSlot(Canvas canvas, RectF rect, Bitmap icon, String label, boolean pressed) {
        float inset = pressed ? 1.8f * dp : 0f;
        RectF r = new RectF(rect.left + inset, rect.top + inset, rect.right - inset, rect.bottom - inset);
        float chamfer = 6.5f * dp;

        drawBeveledPlaque(canvas, r, chamfer, pressed, false, true);

        // Inner recessed glow socket behind icon
        float cx = r.centerX();
        float cy = r.centerY() - r.height() * 0.06f;
        paint.setAlpha(255);
        paint.setShader(new RadialGradient(cx, cy, r.width() * 0.44f,
                Color.argb(pressed ? 95 : 52, 232, 186, 98),
                Color.argb(0, 232, 186, 98), Shader.TileMode.CLAMP));
        canvas.drawCircle(cx, cy, r.width() * 0.44f, paint);
        paint.setShader(null);

        if (icon != null) {
            paint.setAlpha(255);
            float padX = r.width() * 0.14f;
            float padTop = r.height() * 0.09f;
            float padBot = r.height() * 0.24f;
            RectF dst = new RectF(r.left + padX, r.top + padTop, r.right - padX, r.bottom - padBot);
            canvas.drawBitmap(icon, null, dst, paint);
        }

        // Translucent obsidian label ribbon along bottom of slot so every slot is self-explanatory
        float barH = Math.max(12.5f * dp, r.height() * 0.23f);
        RectF lblRect = new RectF(r.left + 3f * dp, r.bottom - barH - 2f * dp, r.right - 3f * dp, r.bottom - 2f * dp);
        paint.setColor(Color.argb(185, 8, 10, 15));
        canvas.drawRoundRect(lblRect, 3f * dp, 3f * dp, paint);

        float sz = Math.min(9.6f * dp, barH * 0.78f);
        drawCrispText(canvas, label, r.centerX(), lblRect.centerY() + sz * 0.35f,
                sz, pressed ? Color.rgb(255, 240, 180) : Color.rgb(238, 222, 180));
    }

    private void drawPlaqueButton(Canvas canvas, RectF rect, String label, int iconType,
                                  boolean pressed, boolean accent) {
        drawBeveledPlaque(canvas, rect, 5.5f * dp, pressed, accent, false);

        float sz = Math.min(11.2f * dp, rect.height() * 0.44f);
        if (iconType != ICON_NONE && rect.width() >= 48f * dp) {
            float iconR = Math.min(6.0f * dp, rect.height() * 0.24f);
            float iconCx = rect.left + 11.5f * dp;
            float iconCy = rect.centerY();
            drawMicroIcon(canvas, iconType, iconCx, iconCy, iconR,
                    (pressed || accent) ? Color.rgb(255, 242, 184) : Color.rgb(232, 198, 122));
            float textCx = (iconCx + iconR + rect.right - 4f * dp) * 0.5f;
            drawCrispText(canvas, label, textCx, rect.centerY() + sz * 0.35f,
                    sz, Color.rgb(248, 236, 204));
        } else {
            drawCrispText(canvas, label, rect.centerX(), rect.centerY() + sz * 0.35f,
                    sz, Color.rgb(248, 236, 204));
        }
    }

    private void drawMicroIcon(Canvas canvas, int iconType, float cx, float cy, float r, int color) {
        paint.setShader(null);
        strokePaint.setShader(null);
        strokePaint.setStrokeCap(Paint.Cap.ROUND);
        strokePaint.setStrokeJoin(Paint.Join.ROUND);
        strokePaint.setColor(color);
        paint.setColor(color);

        switch (iconType) {
            case ICON_MAP: {
                // Folded dungeon map zig-zag icon
                strokePaint.setStrokeWidth(1.3f * dp);
                tmpPath.reset();
                tmpPath.moveTo(cx - r, cy - r * 0.65f);
                tmpPath.lineTo(cx - r * 0.32f, cy - r * 0.90f);
                tmpPath.lineTo(cx + r * 0.32f, cy - r * 0.55f);
                tmpPath.lineTo(cx + r, cy - r * 0.82f);
                tmpPath.lineTo(cx + r, cy + r * 0.65f);
                tmpPath.lineTo(cx + r * 0.32f, cy + r * 0.90f);
                tmpPath.lineTo(cx - r * 0.32f, cy + r * 0.55f);
                tmpPath.lineTo(cx - r, cy + r * 0.82f);
                tmpPath.close();
                canvas.drawPath(tmpPath, strokePaint);
                canvas.drawLine(cx - r * 0.32f, cy - r * 0.85f, cx - r * 0.32f, cy + r * 0.52f, strokePaint);
                canvas.drawLine(cx + r * 0.32f, cy - r * 0.52f, cx + r * 0.32f, cy + r * 0.85f, strokePaint);
                break;
            }
            case ICON_SOUND_ON:
            case ICON_SOUND_MUTE: {
                // Speaker cone
                tmpPath.reset();
                tmpPath.moveTo(cx - r * 0.90f, cy - r * 0.36f);
                tmpPath.lineTo(cx - r * 0.42f, cy - r * 0.36f);
                tmpPath.lineTo(cx + r * 0.05f, cy - r * 0.82f);
                tmpPath.lineTo(cx + r * 0.05f, cy + r * 0.82f);
                tmpPath.lineTo(cx - r * 0.42f, cy + r * 0.36f);
                tmpPath.lineTo(cx - r * 0.90f, cy + r * 0.36f);
                tmpPath.close();
                canvas.drawPath(tmpPath, paint);
                strokePaint.setStrokeWidth(1.35f * dp);
                if (iconType == ICON_SOUND_ON) {
                    canvas.drawArc(new RectF(cx - r * 0.15f, cy - r * 0.55f, cx + r * 0.62f, cy + r * 0.55f),
                            -48f, 96f, false, strokePaint);
                    canvas.drawArc(new RectF(cx - r * 0.10f, cy - r * 0.88f, cx + r * 0.95f, cy + r * 0.88f),
                            -45f, 90f, false, strokePaint);
                } else {
                    canvas.drawLine(cx + r * 0.25f, cy - r * 0.42f, cx + r * 0.92f, cy + r * 0.42f, strokePaint);
                    canvas.drawLine(cx + r * 0.92f, cy - r * 0.42f, cx + r * 0.25f, cy + r * 0.42f, strokePaint);
                }
                break;
            }
            case ICON_SKILLS: {
                // 4-point arcane star
                tmpPath.reset();
                tmpPath.moveTo(cx, cy - r);
                tmpPath.lineTo(cx + r * 0.32f, cy - r * 0.32f);
                tmpPath.lineTo(cx + r, cy);
                tmpPath.lineTo(cx + r * 0.32f, cy + r * 0.32f);
                tmpPath.lineTo(cx, cy + r);
                tmpPath.lineTo(cx - r * 0.32f, cy + r * 0.32f);
                tmpPath.lineTo(cx - r, cy);
                tmpPath.lineTo(cx - r * 0.32f, cy - r * 0.32f);
                tmpPath.close();
                canvas.drawPath(tmpPath, paint);
                break;
            }
            case ICON_HELP: {
                // Circled '?' glyph
                strokePaint.setStrokeWidth(1.3f * dp);
                canvas.drawCircle(cx, cy, r * 0.92f, strokePaint);
                textPaint.setTextSize(r * 1.45f);
                textPaint.setColor(color);
                canvas.drawText("?", cx, cy + r * 0.52f, textPaint);
                break;
            }
            case ICON_KEYS: {
                // Miniature 3x2 tactile key grid
                strokePaint.setStrokeWidth(1.25f * dp);
                canvas.drawRoundRect(new RectF(cx - r, cy - r * 0.68f, cx + r, cy + r * 0.68f),
                        1.5f * dp, 1.5f * dp, strokePaint);
                float d = r * 0.16f;
                for (int row = 0; row < 2; row++) {
                    float ky = cy + (row == 0 ? -r * 0.24f : r * 0.24f);
                    for (int col = -1; col <= 1; col++) {
                        canvas.drawCircle(cx + col * r * 0.52f, ky, d, paint);
                    }
                }
                break;
            }
            case ICON_BACK: {
                // Crisp left-return chevron arrow
                strokePaint.setStrokeWidth(1.6f * dp);
                tmpPath.reset();
                tmpPath.moveTo(cx + r * 0.25f, cy - r * 0.72f);
                tmpPath.lineTo(cx - r * 0.65f, cy);
                tmpPath.lineTo(cx + r * 0.25f, cy + r * 0.72f);
                canvas.drawPath(tmpPath, strokePaint);
                canvas.drawLine(cx - r * 0.52f, cy, cx + r * 0.85f, cy, strokePaint);
                break;
            }
        }
    }

    private void drawCrispText(Canvas canvas, String text, float x, float y, float size, int color) {
        shadowTextPaint.setTextSize(size);
        shadowTextPaint.setStrokeWidth(Math.max(2f, size * 0.22f));
        canvas.drawText(text, x, y, shadowTextPaint);
        textPaint.setTextSize(size);
        textPaint.setColor(color);
        canvas.drawText(text, x, y, textPaint);
    }

    @Override
    public boolean onTouchEvent(MotionEvent event) {
        final int action = event.getActionMasked();
        final int idx = event.getActionIndex();
        final int pid = event.getPointerId(idx);
        final float x = event.getX(idx);
        final float y = event.getY(idx);

        // When keyboard is expanded, only intercept the top-right collapse pill
        if (keyboardExpanded) {
            if (action == MotionEvent.ACTION_DOWN && hitRect(topKbToggleRect, x, y, 8f * dp)) {
                pressedControl = 40;
                invalidate();
                return true;
            }
            if (pressedControl == 40) {
                if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL) {
                    boolean fire = (action == MotionEvent.ACTION_UP) && hitRect(topKbToggleRect, x, y, 12f * dp);
                    pressedControl = -1;
                    invalidate();
                    if (fire && listener != null) listener.onToggleKeyboard();
                }
                return true;
            }
            return false;
        }

        // Non-dungeon menu/naming screens: only intercept the bottom dark-gold 4-button bar
        if (!inDungeon) {
            if (action == MotionEvent.ACTION_DOWN) {
                for (int i = 0; i < 4; i++) {
                    if (hitRect(menuBtnRects[i], x, y, 4f * dp)) {
                        pressedControl = 50 + i;
                        invalidate();
                        return true;
                    }
                }
                return false;
            }
            if (pressedControl >= 50 && pressedControl <= 53) {
                if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL) {
                    int ctrl = pressedControl;
                    pressedControl = -1;
                    invalidate();
                    if (action == MotionEvent.ACTION_UP) {
                        triggerMenuControl(ctrl - 50);
                    }
                }
                return true;
            }
            return false;
        }

        // In-dungeon popup/menu open: ONLY intercept the ultra-slim 34dp bottom popup bar!
        // All touches above go cleanly through to the popup (scrolling, tapping items, selecting).
        if (popupOpen) {
            if (action == MotionEvent.ACTION_DOWN) {
                for (int i = 0; i < 4; i++) {
                    if (hitRect(popupBtnRects[i], x, y, 4f * dp)) {
                        pressedControl = 60 + i;
                        invalidate();
                        return true;
                    }
                }
                return false;
            }
            if (pressedControl >= 60 && pressedControl <= 63) {
                if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL) {
                    int ctrl = pressedControl;
                    pressedControl = -1;
                    invalidate();
                    if (action == MotionEvent.ACTION_UP) {
                        if (listener != null) listener.onUiClick();
                        switch (ctrl - 60) {
                            case 0: sendActionKey(KeyEvent.KEYCODE_ESCAPE); break;
                            case 1: sendChar("<"); break;
                            case 2: sendChar(">"); break;
                            case 3: if (listener != null) listener.onToggleKeyboard(); break;
                        }
                    }
                }
                return true;
            }
            return false;
        }

        switch (action) {
            case MotionEvent.ACTION_DOWN:
            case MotionEvent.ACTION_POINTER_DOWN: {
                if (dpadPointerId == -1 && hitCircle(dpadRect, x, y, 10f * dp)) {
                    dpadPointerId = pid;
                    activeDir = computeDpadDir(x, y);
                    if (activeDir >= 0 && activeDir < 8) {
                        sendChar(DIR_CHARS[activeDir]);
                        repeatHandler.removeCallbacks(dpadRepeatRunnable);
                        repeatHandler.postDelayed(dpadRepeatRunnable, 260);
                    } else if (activeDir == 8) {
                        sendChar(".");
                    }
                    invalidate();
                    return true;
                }
                int ctrl = hitDungeonControl(x, y);
                if (ctrl != -1) {
                    pressedControl = ctrl;
                    invalidate();
                    return true;
                }
                return false;
            }
            case MotionEvent.ACTION_MOVE: {
                if (dpadPointerId != -1) {
                    int pIndex = event.findPointerIndex(dpadPointerId);
                    if (pIndex >= 0) {
                        int newDir = computeDpadDir(event.getX(pIndex), event.getY(pIndex));
                        if (newDir != activeDir) {
                            activeDir = newDir;
                            repeatHandler.removeCallbacks(dpadRepeatRunnable);
                            if (activeDir >= 0 && activeDir < 8) {
                                sendChar(DIR_CHARS[activeDir]);
                                repeatHandler.postDelayed(dpadRepeatRunnable, 220);
                            }
                            invalidate();
                        }
                    }
                    return true;
                }
                return pressedControl != -1;
            }
            case MotionEvent.ACTION_UP:
            case MotionEvent.ACTION_POINTER_UP:
            case MotionEvent.ACTION_CANCEL: {
                if (pid == dpadPointerId) {
                    dpadPointerId = -1;
                    activeDir = -1;
                    repeatHandler.removeCallbacks(dpadRepeatRunnable);
                    invalidate();
                    return true;
                }
                if (pressedControl != -1) {
                    int ctrl = pressedControl;
                    pressedControl = -1;
                    invalidate();
                    if (action != MotionEvent.ACTION_CANCEL) {
                        triggerDungeonControl(ctrl);
                    }
                    return true;
                }
                return false;
            }
        }
        return false;
    }

    private int computeDpadDir(float x, float y) {
        float dx = x - dpadRect.centerX();
        float dy = y - dpadRect.centerY();
        float dist = (float) Math.hypot(dx, dy);
        if (dist < dpadRect.width() * 0.16f) {
            return 8;
        }
        double angle = Math.atan2(dy, dx);
        if (angle < 0) angle += Math.PI * 2.0;
        return ((int) Math.round(angle / (Math.PI / 4.0))) % 8;
    }

    private int hitDungeonControl(float x, float y) {
        if (!interactKey.isEmpty() && !interactLabel.isEmpty() && hitRect(interactBarRect, x, y, 6f * dp)) return 15;
        if (hitCircle(btnPickupRect, x, y, 4f * dp)) return 14;
        if (hitCircle(btnExploreRect, x, y, 4f * dp)) return 10;
        if (hitCircle(btnRestRect, x, y, 4f * dp)) return 11;
        if (hitRect(mapBtnRect, x, y, 5f * dp)) return 12;
        if (hitRect(soundBtnRect, x, y, 5f * dp)) return 13;
        for (int i = 0; i < 5; i++) {
            if (hitRect(slotRects[i], x, y, 3f * dp)) return 20 + i;
        }
        for (int i = 0; i < 4; i++) {
            if (hitRect(utilRects[i], x, y, 3f * dp)) return 30 + i;
        }
        return -1;
    }

    private void triggerMenuControl(int idx) {
        if (listener != null) listener.onUiClick();
        switch (idx) {
            case 0: sendActionKey(KeyEvent.KEYCODE_ESCAPE); break;  // Back
            case 1: sendChar("*"); break;                           // Random name / choice
            case 2: if (listener != null) listener.onToggleKeyboard(); break; // Open dark-gold keyboard
            case 3: sendActionKey(KeyEvent.KEYCODE_ENTER); break;   // Confirm / Begin!
        }
    }

    private void triggerDungeonControl(int ctrl) {
        if (ctrl == 13) {
            if (listener != null) listener.onToggleSound();
            return;
        }
        if (listener != null) listener.onUiClick();
        switch (ctrl) {
            case 10: sendChar("o"); break;                                // Auto-explore
            case 11: sendChar("5"); break;                                // Rest & recover
            case 12: sendChar("X"); break;                                // Level map overview
            case 14: sendChar("g"); break;                                // Always-available Pickup ('g')
            case 15: if (!interactKey.isEmpty()) sendChar(interactKey); break; // Contextual Pickup / Stairs / Shop / Altar
            case 20: sendActionKey(KeyEvent.KEYCODE_TAB); break;          // Autofight nearest monster
            case 21: sendChar("f"); break;                                // Fire / quiver action
            case 22: sendChar("q"); break;                                // Quaff potion
            case 23: sendChar("r"); break;                                // Read scroll
            case 24: sendChar("i"); break;                                // Inventory
            case 30: sendChar("m"); break;                                // Skills menu
            case 31: sendChar("?"); break;                                // Help '?'
            case 32: if (listener != null) listener.onToggleKeyboard(); break;
            case 33: sendActionKey(KeyEvent.KEYCODE_ESCAPE); break;       // Esc / Back
        }
    }

    private void sendChar(String ch) {
        SDLActivity.sendHudText(ch);
    }

    private void sendActionKey(int keyCode) {
        SDLActivity.onNativeKeyDown(keyCode);
        SDLActivity.onNativeKeyUp(keyCode);
    }

    private boolean hitRect(RectF r, float x, float y, float slop) {
        return x >= r.left - slop && x <= r.right + slop && y >= r.top - slop && y <= r.bottom + slop;
    }

    private boolean hitCircle(RectF r, float x, float y, float slop) {
        float dx = x - r.centerX();
        float dy = y - r.centerY();
        float rad = r.width() * 0.5f + slop;
        return dx * dx + dy * dy <= rad * rad;
    }
}
