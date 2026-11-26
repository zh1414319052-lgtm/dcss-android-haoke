// SPDX-License-Identifier: GPL-2.0-or-later
// Adapted from Haoke native signed update notification client, 2026.
package org.develz.crawl.updates;

import org.develz.crawl.BuildConfig;

/** QA and stable builds use distinct installed package IDs and update channels. */
public final class UpdateAppIdentity {
    public static final String APPLICATION_ID = "org.develz.crawl.haoke";
    public static final String QA_APPLICATION_ID = "org.develz.crawl.haoke.qa";

    private UpdateAppIdentity() { }

    public static String channel(String applicationId) {
        return channel(applicationId, BuildConfig.DEBUG);
    }

    static String channel(String applicationId, boolean debug) {
        if (APPLICATION_ID.equals(applicationId)) {
            return debug ? "qa" : "stable";
        }
        if (QA_APPLICATION_ID.equals(applicationId)) {
            return "qa";
        }
        return null;
    }
}
