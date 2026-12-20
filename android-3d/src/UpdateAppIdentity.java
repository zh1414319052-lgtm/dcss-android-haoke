// SPDX-License-Identifier: GPL-2.0-or-later
package org.develz.crawl.updates;

public final class UpdateAppIdentity {
    public static final String APPLICATION_ID = "org.develz.crawl.haoke.slice3d";
    static String channel(String applicationId) {
        return APPLICATION_ID.equals(applicationId) && !com.godot.game.BuildConfig.DEBUG ? "stable" : null;
    }
    private UpdateAppIdentity() {}
}
