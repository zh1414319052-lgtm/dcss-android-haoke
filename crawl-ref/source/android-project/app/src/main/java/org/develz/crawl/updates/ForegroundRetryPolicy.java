// SPDX-License-Identifier: GPL-2.0-or-later
// Adapted from Haoke native signed update notification client, 2026.
package org.develz.crawl.updates;

/** Bounded retries belong to the foreground launcher session, never a background worker. */
public final class ForegroundRetryPolicy {
    private int retries;

    public long nextDelay() {
        if (retries == 0) {
            retries++;
            return 60000L;
        }
        if (retries == 1) {
            retries++;
            return 300000L;
        }
        return -1L;
    }

    public void reset() {
        retries = 0;
    }
}
