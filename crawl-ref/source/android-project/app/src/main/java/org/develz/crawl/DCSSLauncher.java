package org.develz.crawl;

import android.content.ActivityNotFoundException;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Bundle;
import android.text.Editable;
import android.text.TextWatcher;
import android.util.Log;
import android.view.View;
import android.widget.AdapterView;
import android.widget.ArrayAdapter;
import android.widget.CompoundButton;
import android.widget.EditText;
import android.widget.Spinner;
import android.widget.Toast;

import java.io.File;
import java.io.FileWriter;
import java.io.IOException;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.appcompat.widget.SwitchCompat;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;

import org.develz.crawl.updates.HaokeUpdateUi;
import org.develz.crawl.updates.UpdateAppIdentity;

public class DCSSLauncher extends AppCompatActivity implements AdapterView.OnItemSelectedListener, TextWatcher, CompoundButton.OnCheckedChangeListener, HaokeUpdateUi.Host {

    public final static String TAG = "LAUNCHER";

    public static final int MIN_KEYBOARD_SIZE_DP = 20;
    public static final int MAX_KEYBOARD_SIZE_DP = 80;
    public static final String HAOKE_TOOLS_URL = "https://haoke.org";
    public static final String UPSTREAM_URL = "https://github.com/crawl/crawl";

    private static final String INIT_FILE = "/init.txt";

    // Crawl's init file
    private File initFile;

    // Android options
    private SharedPreferences preferences;

    // Current keyboard type
    private int keyboardOption;

    // Extra keyboard options
    private int extraKeyboardOption;

    // Keyboard size input
    EditText ksizeEditText;

    // Keyboard size in pixels
    private float keyboardSizePx;

    // Default keyboard size in dp
    private int defaultKbSizeDp;

    // Screen density
    private float density;

    // Full screen input
    SwitchCompat fullScreenSwitch;

    // Full screen
    private boolean fullScreen;

    // Foreground-only signed update notification controller (launcher only)
    private HaokeUpdateUi updateUi;
    private boolean launcherResumed;
    private AlertDialog activeAboutDialog;

    @Override
    protected void attachBaseContext(Context newBase) {
        super.attachBaseContext(LocaleHelper.wrap(newBase));
    }

    /**
     * Parses and clamps keyboard height in dp into [MIN_KEYBOARD_SIZE_DP, MAX_KEYBOARD_SIZE_DP].
     * Returns defaultDp if raw is blank or not a valid integer.
     */
    public static int clampKeyboardSizeDp(String raw, int defaultDp) {
        if (raw == null) {
            return defaultDp;
        }
        String trimmed = raw.trim();
        if (trimmed.isEmpty()) {
            return defaultDp;
        }
        try {
            int parsed = Integer.parseInt(trimmed);
            if (parsed < MIN_KEYBOARD_SIZE_DP) {
                return MIN_KEYBOARD_SIZE_DP;
            }
            if (parsed > MAX_KEYBOARD_SIZE_DP) {
                return MAX_KEYBOARD_SIZE_DP;
            }
            return parsed;
        } catch (NumberFormatException e) {
            return defaultDp;
        }
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {

        super.onCreate(savedInstanceState);
        setContentView(R.layout.launcher);

        View root = findViewById(R.id.launcherRoot);
        if (root != null) {
            ViewCompat.setOnApplyWindowInsetsListener(root, (v, windowInsets) -> {
                Insets bars = windowInsets.getInsets(WindowInsetsCompat.Type.systemBars());
                v.setPadding(bars.left, bars.top, bars.right, bars.bottom);
                return windowInsets;
            });
        }

        findViewById(R.id.startButton).setOnClickListener(this::startGame);
        findViewById(R.id.editInitFile).setOnClickListener(this::editInitFile);
        findViewById(R.id.morgueButton).setOnClickListener(this::openMorgue);
        findViewById(R.id.modsButton).setOnClickListener(this::openMods);
        findViewById(R.id.aboutButton).setOnClickListener(this::showAboutDialog);
        View checkUpdatesButton = findViewById(R.id.checkUpdatesButton);
        if (checkUpdatesButton != null) {
            checkUpdatesButton.setOnClickListener(this::checkForUpdates);
        }

        if (UpdateAppIdentity.channel(getPackageName()) != null) {
            updateUi = new HaokeUpdateUi(this, this);
        }

        android.widget.TextView settingsToggle = findViewById(R.id.advancedSettingsToggle);
        View settingsPanel = findViewById(R.id.advancedSettingsPanel);
        if (settingsToggle != null && settingsPanel != null) {
            settingsToggle.setOnClickListener(v -> {
                boolean opening = (settingsPanel.getVisibility() != View.VISIBLE);
                settingsPanel.setVisibility(opening ? View.VISIBLE : View.GONE);
                settingsToggle.setText(opening ? R.string.advanced_settings_open : R.string.advanced_settings_closed);
            });
        }

        boolean isPC = getPackageManager().hasSystemFeature(PackageManager.FEATURE_PC);
        boolean isTV = getPackageManager().hasSystemFeature(PackageManager.FEATURE_LEANBACK);
        int defaultKeyboard = 1;
        if (isPC || isTV) {
            defaultKeyboard = 0;
        }

        preferences = getPreferences(Context.MODE_PRIVATE);
        keyboardOption = preferences.getInt("keyboard", defaultKeyboard);
        extraKeyboardOption = preferences.getInt("extra_keyboard", 0);
        fullScreen = preferences.getBoolean("full_screen", true);

        // Density is the relationship between px and dp
        density = getResources().getDisplayMetrics().density;
        defaultKbSizeDp = Math.round(getResources().getDimension(R.dimen.key_height) / density);
        int keyboardSizeDp = clampKeyboardSizeDp(
                Integer.toString(preferences.getInt("keyboard_size", defaultKbSizeDp)),
                defaultKbSizeDp);
        keyboardSizePx = keyboardSizeDp * density;

        // Keyboard spinner
        Spinner keyboardSpinner = findViewById(R.id.keyboardSpinner);
        ArrayAdapter<CharSequence> arrayAdapter = ArrayAdapter.createFromResource(
                this, R.array.keyboard_options, android.R.layout.simple_spinner_item);
        arrayAdapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);
        keyboardSpinner.setAdapter(arrayAdapter);
        keyboardSpinner.setOnItemSelectedListener(this);
        keyboardSpinner.setSelection(keyboardOption);

        // Extra keyboard spinner
        Spinner extraKeyboardSpinner = findViewById(R.id.extraKeyboardSpinner);
        ArrayAdapter<CharSequence> extraArrayAdapter = ArrayAdapter.createFromResource(
                this, R.array.extra_keyboard_options, android.R.layout.simple_spinner_item);
        extraArrayAdapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);
        extraKeyboardSpinner.setAdapter(extraArrayAdapter);
        extraKeyboardSpinner.setOnItemSelectedListener(this);
        extraKeyboardSpinner.setSelection(extraKeyboardOption);

        // Keyboard size input
        ksizeEditText = findViewById(R.id.keyboardSize);
        ksizeEditText.setText(Integer.toString(keyboardSizeDp));
        ksizeEditText.addTextChangedListener(this);
        ksizeEditText.setOnFocusChangeListener((v, hasFocus) -> {
            if (!hasFocus) {
                normalizeKeyboardSizeInput();
            }
        });

        // Full screen switch
        fullScreenSwitch = findViewById(R.id.fullScreen);
        fullScreenSwitch.setChecked(fullScreen);
        fullScreenSwitch.setOnCheckedChangeListener(this);

        // Create the init file if needed
        initFile = new File(getExternalFilesDir(null) + INIT_FILE);
        resetInitFile(false);

        // TV users get a warning
        if (isTV) {
            boolean shown = preferences.getBoolean("tv_warning_shown", false);
            if (!shown) {
                AlertDialog.Builder builder = new AlertDialog.Builder(DCSSLauncher.this);
                builder.setMessage(R.string.tv_warning);
                builder.setCancelable(false);
                builder.setNegativeButton(R.string.ok, (dialog, which) -> dialog.cancel());
                builder.create().show();
                preferences.edit().putBoolean("tv_warning_shown", true).apply();
            }
        }
    }

    private void normalizeKeyboardSizeInput() {
        String current = ksizeEditText.getText() != null ? ksizeEditText.getText().toString() : "";
        int clamped = clampKeyboardSizeDp(current, defaultKbSizeDp);
        keyboardSizePx = clamped * density;
        preferences.edit().putInt("keyboard_size", clamped).apply();
        String expected = Integer.toString(clamped);
        if (!expected.equals(current)) {
            ksizeEditText.setText(expected);
            ksizeEditText.setSelection(expected.length());
        }
    }

    // Start game
    private void startGame(View v) {
        normalizeKeyboardSizeInput();
        Intent intent = new Intent(getBaseContext(), DungeonCrawlStoneSoup.class);
        intent.putExtra("keyboard", keyboardOption);
        intent.putExtra("extra_keyboard", extraKeyboardOption);
        intent.putExtra("keyboard_size", Math.round(keyboardSizePx));
        intent.putExtra("full_screen", fullScreen);
        startActivity(intent);
    }

    // Reset the init file
    private void resetInitFile(boolean force) {
        if (!initFile.exists() || force) {
            try (FileWriter writer = new FileWriter(initFile)) {
                writer.flush();
            } catch (IOException e) {
                Log.e(TAG, "Can't write init file: " + e.getMessage());
            }
        }
    }

    // Edit init file
    private void editInitFile(View v) {
        Intent intent = new Intent(getBaseContext(), DCSSTextEditor.class);
        intent.putExtra("file", initFile);
        startActivity(intent);
    }

    // Open morgue
    private void openMorgue(View v) {
        Intent intent = new Intent(getBaseContext(), DCSSMorgue.class);
        startActivity(intent);
    }

    // Open mods
    private void openMods(View v) {
        Intent intent = new Intent(getBaseContext(), DCSSMods.class);
        startActivity(intent);
    }

    @Override
    protected void onResume() {
        super.onResume();
        launcherResumed = true;
        if (updateUi != null) {
            updateUi.resume();
        }
    }

    @Override
    protected void onPause() {
        launcherResumed = false;
        if (updateUi != null) {
            updateUi.pause();
        }
        super.onPause();
    }

    @Override
    protected void onDestroy() {
        if (activeAboutDialog != null) {
            activeAboutDialog.dismiss();
            activeAboutDialog = null;
        }
        if (updateUi != null) {
            updateUi.close();
            updateUi = null;
        }
        super.onDestroy();
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus && launcherResumed && updateUi != null) {
            updateUi.refresh();
        }
    }

    @Override
    public boolean isSafeForUpdates(boolean manual) {
        return launcherResumed
                && (manual || hasWindowFocus())
                && (activeAboutDialog == null || !activeAboutDialog.isShowing());
    }

    @Override
    public void onDialogShown(AlertDialog dialog) {
        // Standard AppCompat dark theme dialog matches the launcher palette.
    }

    private void checkForUpdates(View v) {
        if (updateUi != null) {
            updateUi.manual();
        } else {
            new AlertDialog.Builder(this)
                    .setTitle(R.string.updates_title)
                    .setMessage(R.string.updates_unregistered)
                    .setPositiveButton(R.string.ok, null)
                    .show();
        }
    }

    // Show About dialog with upstream attribution and Haoke Tools external link
    private void showAboutDialog(View v) {
        String versionName = "unknown";
        try {
            PackageInfo info = getPackageManager().getPackageInfo(getPackageName(), 0);
            if (info.versionName != null) {
                versionName = info.versionName;
            }
        } catch (PackageManager.NameNotFoundException e) {
            Log.w(TAG, "Unable to read versionName: " + e.getMessage());
        }

        if (activeAboutDialog != null && activeAboutDialog.isShowing()) {
            activeAboutDialog.dismiss();
        }
        String message = getString(R.string.about_message, versionName)
                + "\n\n" + getString(R.string.updates_privacy);
        activeAboutDialog = new AlertDialog.Builder(this)
                .setTitle(R.string.about_title)
                .setMessage(message)
                .setPositiveButton(R.string.ok, (dialog, which) -> dialog.dismiss())
                .setNeutralButton(R.string.about_haoke_link, (dialog, which) -> openExternalUrl(HAOKE_TOOLS_URL))
                .setNegativeButton(R.string.about_upstream_link, (dialog, which) -> openExternalUrl(UPSTREAM_URL))
                .create();
        activeAboutDialog.setOnDismissListener(d -> {
            if (activeAboutDialog == d) {
                activeAboutDialog = null;
            }
        });
        activeAboutDialog.show();
    }

    private void openExternalUrl(String url) {
        try {
            Intent intent = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
            startActivity(intent);
        } catch (ActivityNotFoundException e) {
            Toast.makeText(this, R.string.browser_open_error, Toast.LENGTH_SHORT).show();
        }
    }

    // Keyboard changed
    @Override
    public void onItemSelected(AdapterView<?> parent, View view, int position, long id) {
        if (parent.getId() == R.id.keyboardSpinner) {
            keyboardOption = position;
            preferences.edit().putInt("keyboard", position).apply();
        } else if (parent.getId() == R.id.extraKeyboardSpinner) {
            extraKeyboardOption = position;
            preferences.edit().putInt("extra_keyboard", position).apply();
        }
    }

    @Override
    public void onNothingSelected(AdapterView<?> parent) {
        // This shouldn't happen
    }

    @Override
    public void beforeTextChanged(CharSequence charSequence, int i, int i1, int i2) {}

    @Override
    public void onTextChanged(CharSequence charSequence, int i, int i1, int i2) {
        String text = charSequence != null ? charSequence.toString().trim() : "";
        if (text.isEmpty()) {
            return;
        }
        try {
            int parsed = Integer.parseInt(text);
            int clamped = clampKeyboardSizeDp(text, defaultKbSizeDp);
            if (parsed == clamped) {
                keyboardSizePx = clamped * density;
                preferences.edit().putInt("keyboard_size", clamped).apply();
            }
        } catch (NumberFormatException e) {
            Log.w(TAG, "Invalid keyboard size input: " + text);
        }
    }

    @Override
    public void afterTextChanged(Editable editable) {}

    @Override
    public void onCheckedChanged(CompoundButton compoundButton, boolean b) {
        fullScreen = b;
        preferences.edit().putBoolean("full_screen", fullScreen).apply();
    }

}
