package com.vesper.home;

import android.content.ContentResolver;
import android.content.Context;
import android.content.SharedPreferences;
import android.os.StatFs;
import android.provider.Settings;

/**
 * Fire TV fork, Fire OS 7: apps can't clear other apps' caches and StorageManager won't either, but Android trims
 * every cache itself when it believes storage is low. So the low-storage limit is raised for a minute or two, until
 * the space has been freed, then put back exactly as it was. Needs WRITE_SECURE_SETTINGS.
 */
final class CacheSweep {
    private static final String STORE = "cache_sweep", PENDING = "pending";
    private static final String[] KEYS = {"sys_storage_threshold_percentage", "sys_storage_threshold_max_bytes",
            "sys_storage_cache_max_bytes"};
    private static final String[] LOW = {"80", "10000000000", "0"};

    private CacheSweep() {}

    private static long free() {
        return new StatFs("/data").getAvailableBytes();
    }

    /** Returns the bytes freed, or -1 if the settings couldn't be changed. Blocks for up to three minutes. */
    static long run(Context c) {
        ContentResolver cr = c.getContentResolver();
        SharedPreferences st = c.getSharedPreferences(STORE, Context.MODE_PRIVATE);
        restore(c);
        SharedPreferences.Editor e = st.edit().putBoolean(PENDING, true);
        for (String k : KEYS) e.putString(k, Settings.Global.getString(cr, k));
        e.commit(); // on disk before anything changes, so a restart can put it back
        long before = free();
        try {
            for (int i = 0; i < KEYS.length; i++) if (!Settings.Global.putString(cr, KEYS[i], LOW[i])) return -1;
            long best = before, quietSince = 0, start = System.currentTimeMillis();
            while (System.currentTimeMillis() - start < 180_000) {
                Thread.sleep(5000);
                long now = free();
                if (now > best + (1L << 20)) {
                    best = now;
                    quietSince = System.currentTimeMillis();
                } else if (quietSince != 0 && System.currentTimeMillis() - quietSince > 20_000) {
                    break; // the space has stopped growing: done
                }
            }
        } catch (InterruptedException ignored) {
        } catch (SecurityException se) {
            return -1;
        } finally {
            restore(c);
        }
        return Math.max(0, free() - before);
    }

    /** Puts the limits back if a sweep set them (also after one cut short by a restart). */
    static void restore(Context c) {
        SharedPreferences st = c.getSharedPreferences(STORE, Context.MODE_PRIVATE);
        if (!st.getBoolean(PENDING, false)) return;
        try {
            for (String k : KEYS) Settings.Global.putString(c.getContentResolver(), k, st.getString(k, null));
            st.edit().clear().apply();
        } catch (SecurityException ignored) {}
    }
}
