package com.vesper.home;

import android.os.Build;
import android.util.Log;
import android.view.accessibility.AccessibilityNodeInfo;

/**
 * Fire TV fork: Vesper back at once after Home on Fire OS 7 (Android 9). There Android holds back every app's start for
 * 5 seconds after a Home press, except starts by the app in front: Amazon's home screen. So where Vesper is in that
 * screen's row of apps, this presses its tile there. Otherwise the Home button service starts Vesper the plain way, as
 * before. Fire OS 8 doesn't need it.
 */
final class FireHome {
    private FireHome() {}

    private static final String TAG = "VesperFireHome";

    static boolean needed() { return Build.VERSION.SDK_INT < 30; }

    /** Presses the tile called {@code label} in {@code root}, Amazon's home screen; false when it isn't there. */
    static boolean pressTile(AccessibilityNodeInfo root, String label) {
        try {
            if (root == null || label.isEmpty()) return false;
            for (AccessibilityNodeInfo n : root.findAccessibilityNodeInfosByText(label)) {
                if (!n.isClickable() || n.getContentDescription() == null || !label.contentEquals(n.getContentDescription())) continue;
                boolean pressed = n.performAction(AccessibilityNodeInfo.ACTION_CLICK);
                Log.i(TAG, "tile pressed: " + pressed);
                return pressed;
            }
            Log.i(TAG, "no tile");
        } catch (Throwable t) {
            Log.w(TAG, "tile: " + t);
        }
        return false;
    }
}
