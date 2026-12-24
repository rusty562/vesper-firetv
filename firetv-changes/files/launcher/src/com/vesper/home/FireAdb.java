package com.vesper.home;

import android.content.Context;

/**
 * Fire TV fork: on-device adb for Fire OS. Fire OS hangs up on adb connections that come in over 127.0.0.1, but takes
 * them on the box's own network address. So this tries loopback first (Shield, Google TV), then this box's own LAN
 * addresses, then, for plain "settings put/delete" commands, Android's Settings API directly.
 * Kept in its own file so official updates rarely touch it; AdbLocal only calls in here.
 */
final class FireAdb {
    private FireAdb() {}

    static String exec(Context c, String cmd, boolean ask) {
        synchronized (AdbLocal.class) {
            try {
                AdbLocal.host = "127.0.0.1";
                String out = AdbLocal.exec(c, 5555, null, cmd, ask);
                if (out != null || stop()) return out;
                for (String h : ownAddresses()) {
                    AdbLocal.host = h;
                    out = AdbLocal.exec(c, 5555, null, cmd, ask);
                    if (out != null || stop()) return out;
                }
            } finally {
                AdbLocal.host = "127.0.0.1";
            }
            String out = settingsDirect(c, cmd);
            if (out != null) AdbLocal.state = "ok";
            return out;
        }
    }

    private static boolean stop() { return "waiting".equals(AdbLocal.state) || "denied".equals(AdbLocal.state); }

    /**
     * Without on-device adb (Fire OS refuses it), a command made only of "settings put/delete global|secure ..."
     * is applied straight through Android's Settings API, which works once Vesper has been granted
     * WRITE_SECURE_SETTINGS from a computer (adb shell pm grant com.vesper.home android.permission.WRITE_SECURE_SETTINGS).
     * Returns what the shell would have printed, or null if the command is anything else or can't be applied.
     */
    static String settingsDirect(Context c, String cmd) {
        if (c.checkSelfPermission("android.permission.WRITE_SECURE_SETTINGS")
                != android.content.pm.PackageManager.PERMISSION_GRANTED) return null;
        String body = cmd.trim(), marker = null;
        java.util.regex.Matcher m = java.util.regex.Pattern.compile("^\\(\\s*(.*?)\\s*\\)\\s*&&\\s*echo\\s+(\\S+)$", java.util.regex.Pattern.DOTALL).matcher(body);
        if (m.matches()) { body = m.group(1); marker = m.group(2); }
        java.util.List<String[]> ops = new java.util.ArrayList<>();
        for (String part : body.split(";")) {
            part = part.trim();
            if (part.isEmpty()) continue;
            String[] w = part.split("\\s+", 5);
            if (w.length < 4 || !"settings".equals(w[0])) return null;
            boolean put = "put".equals(w[1]);
            if (!put && !"delete".equals(w[1])) return null;
            if (!"global".equals(w[2]) && !"secure".equals(w[2])) return null;
            if (put && w.length < 5) return null;
            String value = put ? unquote(w[4]) : null;
            ops.add(new String[] {w[2], w[3], value});
        }
        if (ops.isEmpty()) return null;
        try {
            android.content.ContentResolver cr = c.getContentResolver();
            for (String[] op : ops) {
                boolean ok = "global".equals(op[0]) ? android.provider.Settings.Global.putString(cr, op[1], op[2])
                        : android.provider.Settings.Secure.putString(cr, op[1], op[2]);
                if (!ok) return null;
            }
        } catch (Throwable t) {
            android.util.Log.w("VesperAdb", "settings fallback failed", t);
            return null;
        }
        android.util.Log.i("VesperAdb", "applied " + ops.size() + " setting(s) directly");
        return marker == null ? "" : marker + "\n";
    }

    private static String unquote(String v) {
        v = v.trim();
        if (v.length() >= 2 && v.startsWith("'") && v.endsWith("'")) v = v.substring(1, v.length() - 1).replace("'\\''", "'");
        return v;
    }

    private static java.util.List<String> ownAddresses() {
        java.util.List<String> list = new java.util.ArrayList<>();
        try {
            for (java.net.NetworkInterface ni : java.util.Collections.list(java.net.NetworkInterface.getNetworkInterfaces())) {
                if (!ni.isUp() || ni.isLoopback()) continue;
                for (java.net.InetAddress a : java.util.Collections.list(ni.getInetAddresses())) {
                    if (a instanceof java.net.Inet4Address) list.add(a.getHostAddress());
                }
            }
        } catch (Throwable ignored) {}
        return list;
    }
}
