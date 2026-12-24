package com.vesper.home;

import android.content.Intent;

/**
 * Fire TV fork: small things the official code calls at one point each. Kept in its own file, so an official update
 * only has to keep the one-line call, which rarely clashes.
 */
final class FireHooks {
    private FireHooks() {}

    /**
     * The official description of the Home button service. Android's Accessibility screen shows a11y_desc_firetv
     * instead (res/xml/home_button_service.xml), since this copy reads two Fire TV screens; it's named here so the
     * official check that every text is used still holds, and the official text stays as it is (no clash on updates).
     */
    static final int OFFICIAL_A11Y_DESC = R.string.a11y_desc;

    /** Before Apps.start opens a page: Fire OS 7 shows Settings inside Amazon's home screen, so the Home button service must leave it alone. */
    static void beforeStart(Intent i) {
        String action = i.getAction();
        if (android.os.Build.VERSION.SDK_INT < 30 && (android.provider.Settings.ACTION_SETTINGS.equals(action)
                || android.provider.Settings.ACTION_DISPLAY_SETTINGS.equals(action)
                || android.provider.Settings.ACTION_BLUETOOTH_SETTINGS.equals(action))) {
            HomeButtonService.holdForSettings();
        }
    }

    /**
     * Fire TV fork: another app (AIOStreams) repeating a Nuvio episode can get its length wrong, so it looks
     * finished. When both report the same episode at about the same position, keep Nuvio's. Positions further
     * apart mean you watched on elsewhere: both stay, and the newest wins as usual.
     */
    static void preferNuvioCopy(java.util.List<Nuvio.Item> list, String nuvioPkg) {
        java.util.Map<String, Nuvio.Item> mine = new java.util.HashMap<>();
        for (Nuvio.Item it : list) if (nuvioPkg.equals(it.pkg)) mine.put(sameEpisodeKey(it), it);
        for (java.util.Iterator<Nuvio.Item> i = list.iterator(); i.hasNext(); ) {
            Nuvio.Item it = i.next();
            if (nuvioPkg.equals(it.pkg)) continue;
            Nuvio.Item own = mine.get(sameEpisodeKey(it));
            if (own == null || Math.abs(own.positionMs - it.positionMs) > 60_000L) continue;
            own.engaged = Math.max(own.engaged, it.engaged);
            i.remove();
        }
    }

    /** Title plus season and episode number; apps word the episode's name differently. */
    private static String sameEpisodeKey(Nuvio.Item it) {
        java.util.regex.Matcher m = java.util.regex.Pattern.compile("S\\d+\\s*:?\\s*E\\d+").matcher(it.episode == null ? "" : it.episode);
        String ep = m.find() ? m.group().replaceAll("[\\s:]", "") : "";
        return it.title.trim().toLowerCase(java.util.Locale.ROOT) + "|" + ep;
    }

    /**
     * The icon of the app a Continue watching title came from, added to the card's picture and hidden until the card
     * is highlighted (HomeActivity shows it on focus); null if unknown.
     */
    static android.view.View sourceBadge(android.content.Context c, android.widget.FrameLayout thumb, String pkg) {
        if (pkg == null || pkg.isEmpty()) return null;
        android.graphics.drawable.Drawable icon = Apps.loadCustomIcon(c, pkg);
        if (icon == null) {
            try { icon = c.getPackageManager().getApplicationIcon(pkg); } catch (Throwable notInstalled) { return null; }
        }
        android.widget.ImageView badge = new android.widget.ImageView(c);
        badge.setImageDrawable(icon);
        badge.setScaleType(android.widget.ImageView.ScaleType.FIT_CENTER);
        badge.setBackground(V.shape(0xCC080A10, 4.5f, V.EDGE_LIGHT));
        badge.setPadding(V.dp(2), V.dp(2), V.dp(2), V.dp(2));
        badge.setVisibility(android.view.View.GONE);
        thumb.addView(badge, U.flp(V.dp(18), V.dp(18), android.view.Gravity.TOP | android.view.Gravity.END, 0, 3, 3, 0));
        return badge;
    }

    /** Dock icons: some Amazon apps only have a wide picture for an icon; cropped to the square tile its name is cut off, so a clearly wide one is shown whole. */
    static void fitWideIcon(android.widget.ImageView ic, android.graphics.drawable.Drawable icon) {
        boolean wide = icon != null && icon.getIntrinsicHeight() > 0 && icon.getIntrinsicWidth() > icon.getIntrinsicHeight() * 1.2f;
        if (!wide) return;
        ic.setScaleType(android.widget.ImageView.ScaleType.FIT_CENTER);
        ic.setPadding(V.dp(2), V.dp(2), V.dp(2), V.dp(2));
    }
}
