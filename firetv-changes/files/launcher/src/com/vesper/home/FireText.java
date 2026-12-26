package com.vesper.home;

/** The Fire TV fork's own on-screen text (English only), kept apart from Vesper's translated strings. */
final class FireText {
    private FireText() {}

    static final String T1 = "Fire TV: Network";
    static final String T2 = "Fire TV: My Fire TV";
    static final String T3 = "Fire TV: Applications";
    static final String T4 = "Fire TV: Accessibility";
    static final String T5 = "Run this once from a computer";
    static final String T6 = "Fire TV doesn't let apps use its own debugging connection. With ADB debugging on, "
            + "run this from a computer on the same Wi-Fi, then try again:\n\nadb shell ";
    static final String T7 = "Close background apps";
    static final String T8 = "Closes recently used apps one by one: Vesper highlights Force stop, you press Select";
    static final String T9 = "Frees memory when the TV feels slow. Apps you're not using are closed; Vesper stays on";
    static final String T10 = " free";
    static final String T11 = "Close";
    static final String T12 = "No other apps were used recently";
    static final String T13 = "Close apps one by one?";
    static final String T14 = "Fire TV doesn't let Vesper close apps itself, so it opens each app's App info page with Force stop "
            + "already highlighted. Press Select to close it and the next app comes up (";
    static final String T15 = " app";
    static final String T16 = " apps";
    static final String T17 = "). Press Back at any time to stop.";
    static final String T18 = "Start";
    static final String T19 = "Done \u00b7 freed ";
    static final String T20 = "Done";
    static final String T21 = "Already closing apps";
    static final String T22 = "Closing background apps\u2026";
    static final String T23 = "Closed background apps \u00b7 freed ";
    static final String T24 = "Background apps closed";
    static final String T25 = "Opens this page of Fire TV's settings";
    static final String T26 = "To clear every app's cache, Vesper needs one permission. With ADB debugging on, run this from a "
            + "computer on the same Wi-Fi, then try again:\n\nadb shell pm grant com.vesper.home "
            + "android.permission.WRITE_SECURE_SETTINGS";
    static final String T27 = "Clear all app caches?";
    static final String T28 = "Deletes the temporary files apps keep to start faster. Your sign-ins, downloads and settings stay. "
            + "Apps may take a moment longer the first time you open them again.";
    static final String T29 = "Yes, clear";
    static final String T30 = "Clearing\u2026";
    static final String T31 = "Couldn't clear the caches";
    static final String T32 = "Freed ";
    static final String T33 = "Done: there was nothing left to clear";
    static final String IP = "IP address";
    static final String IP_HELP = "This TV's address on your network, for connecting to it from a computer. OK opens the network settings";
    static final String IP_WORDS = "ip adb network wifi ethernet lan connect";
    /** The font tucks a dot in under the digits beside it, so an address needs a little room there to be read from afar. */
    static final String IP_DOT = "\u200a.\u200a";
    static final String IP_NONE = "Not connected";
    static final String CLEARING_SLOW = "Clearing\u2026 this takes up to two minutes. You can carry on using the TV.";
}
