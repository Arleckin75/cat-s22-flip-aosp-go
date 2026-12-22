/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cover;

import android.content.ContentResolver;
import android.content.Context;
import android.content.SharedPreferences;
import android.provider.Settings;

import java.util.ArrayList;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Objects;
import java.util.Set;

/**
 * Hides the status bar in chosen apps by writing Settings.Global.policy_control
 * ("immersive.status=pkg1,pkg2" or "immersive.status=*"), which the framework
 * patch 0005 acts on. The choice is kept in this app's preferences so it
 * survives switching the feature off. A policy_control value that this page did
 * not write (set by hand with adb) is never overwritten.
 */
final class StatusBarPolicy {
    static final String KEY_HIDE = "status_hide";
    static final String KEY_ALL = "status_all";
    static final String KEY_PKGS = "status_pkgs";
    private static final String PREFIX = "immersive.status=";

    private StatusBarPolicy() {}

    private static String current(Context context) {
        String value = Settings.Global.getString(context.getContentResolver(),
                Settings.Global.POLICY_CONTROL);
        return value == null || value.isEmpty() || "null".equals(value) ? null : value;
    }

    /** The tokens of a value this page could have written, or null for any other value. */
    private static List<String> parse(String value) {
        if (value == null || !value.startsWith(PREFIX)) return null;
        String rest = value.substring(PREFIX.length());
        if (rest.isEmpty()) return null;
        List<String> tokens = new ArrayList<>();
        for (String token : rest.split(",", -1)) {
            if (!token.equals("*") && !token.matches("[A-Za-z0-9_]+(\\.[A-Za-z0-9_]+)*")) {
                return null;
            }
            if (token.equals("apps")) return null;
            tokens.add(token);
        }
        if (tokens.contains("*") && tokens.size() > 1) return null;
        return tokens;
    }

    /**
     * Brings the saved choice in line with policy_control, which may have been
     * changed by hand. Returns true when it holds a value this page must not touch.
     */
    static boolean adopt(Context context) {
        String value = current(context);
        SharedPreferences.Editor edit = Config.prefs(context).edit();
        if (value == null) {
            // Empty is this page's own state while nothing is chosen; it only
            // means "cleared from outside" when the choice would have written a value.
            SharedPreferences p = Config.prefs(context);
            boolean wrote = p.getBoolean(KEY_ALL, false)
                    || !p.getStringSet(KEY_PKGS, Collections.<String>emptySet()).isEmpty();
            if (wrote) edit.putBoolean(KEY_HIDE, false);
        } else {
            List<String> tokens = parse(value);
            if (tokens == null) return true;
            boolean all = tokens.contains("*");
            edit.putBoolean(KEY_HIDE, true).putBoolean(KEY_ALL, all);
            if (!all) edit.putStringSet(KEY_PKGS, new HashSet<>(tokens));
        }
        edit.apply();
        return false;
    }

    /** Writes policy_control from the saved choice. */
    static void apply(Context context) {
        SharedPreferences p = Config.prefs(context);
        String wanted = null;
        if (p.getBoolean(KEY_HIDE, false)) {
            if (p.getBoolean(KEY_ALL, false)) {
                wanted = PREFIX + "*";
            } else {
                List<String> pkgs = new ArrayList<>(
                        p.getStringSet(KEY_PKGS, Collections.<String>emptySet()));
                Collections.sort(pkgs);
                if (!pkgs.isEmpty()) wanted = PREFIX + String.join(",", pkgs);
            }
        }
        String now = current(context);
        if (now != null && parse(now) == null) return;  // set by hand: leave it
        if (Objects.equals(now, wanted)) return;
        ContentResolver cr = context.getContentResolver();
        Settings.Global.putString(cr, Settings.Global.POLICY_CONTROL, wanted);
    }

    static Set<String> packages(Context context) {
        return new HashSet<>(Config.prefs(context).getStringSet(KEY_PKGS,
                Collections.<String>emptySet()));
    }

    /** Summary line for the "Apps" preference: all, none or a count. */
    static String summary(Context context) {
        SharedPreferences p = Config.prefs(context);
        if (p.getBoolean(KEY_ALL, false)) return context.getString(R.string.pref_status_all);
        int count = packages(context).size();
        return count == 0 ? context.getString(R.string.pref_status_none)
                : context.getString(R.string.pref_status_count, count);
    }
}
