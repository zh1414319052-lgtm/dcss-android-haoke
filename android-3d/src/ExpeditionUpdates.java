// SPDX-License-Identifier: GPL-2.0-or-later
package org.develz.crawl.updates;

import android.app.Activity;
import android.app.AlertDialog;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** Only an idle, visible roster can show an automatic prompt. No checks in a run. */
public final class ExpeditionUpdates extends GodotPlugin implements HaokeUpdateUi.Host {
    private HaokeUpdateUi ui;
    private volatile int surface;
    private boolean foreground, destroyed;

    public ExpeditionUpdates(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "ExpeditionUpdates"; }

    @UsedByGodot public void setSurface(int where) {
        surface = where;
        Activity activity = getActivity();
        if (activity != null) activity.runOnUiThread(this::sync);
    }
    @UsedByGodot public void checkNow() {
        Activity activity = getActivity();
        if (activity != null) activity.runOnUiThread(() -> {
            if (ui != null && isSafeForUpdates(true)) ui.manual();
        });
    }
    private void sync() {
        if (destroyed) return;
        if (ui != null) ui.pause();
        if (!foreground || surface == 0 || getActivity() == null) return;
        if (ui == null) ui = new HaokeUpdateUi(getActivity(), this);
        ui.resume();
    }
    @Override public void onMainResume() {
        foreground = true;
        sync();
    }
    @Override public void onMainPause() {
        foreground = false;
        if (ui != null) ui.pause();
    }
    @Override public void onMainDestroy() {
        destroyed = true;
        if (ui != null) ui.close();
        ui = null;
    }
    @Override public boolean isSafeForUpdates(boolean manual) {
        return !destroyed && foreground && surface == (manual ? 2 : 1);
    }
    @Override public void onDialogShown(AlertDialog dialog) { }
}
