/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cards;

import android.content.Context;
import android.content.SharedPreferences;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

final class Settings {
    static final String WAKE = "wake";
    static final String SECONDS = "seconds";
    static final String DURATION = "duration";    // timer, in seconds
    static final String TRIGGER = "trigger";
    static final String KEEP_ON = "keep_on";
    static final String TIMER_END = "timer_end";  // wall clock ms, 0 = none
    static final String VIBRATE = "vibrate";
    static final String HOURS24 = "hours24";
    static final String BATTERY = "battery";
    static final String DATE = "date";
    static final String SIGNAL = "signal";
    static final String FACE = "face";
    static final String MODE = "mode";
    static final String ALL_APPS = "all_apps";
    static final String APPS = "apps";
    private static final String ORDER = "order";

    static final int MODE_ONCE = 0, MODE_CONTINUOUS = 1;
    static final int TRIGGER_LONG = 0, TRIGGER_DOUBLE = 1, TRIGGER_OFF = 2;

    /** Card names; each is also the preference that switches the card on. */
    static final String TIMER = "timer", NOTIFICATIONS = "notifications", MUSIC = "music",
            WEATHER = "weather", EMOTION = "emotion", CLOCK = "clock";
    private static final List<String> CARDS =
            Arrays.asList(TIMER, NOTIFICATIONS, MUSIC, WEATHER, EMOTION, CLOCK);

    private Settings() {}

    static SharedPreferences prefs(Context context) {
        return context.getSharedPreferences("settings", Context.MODE_PRIVATE);
    }

    static boolean enabled(SharedPreferences prefs, String card) {
        boolean fallback = card.equals(TIMER) || card.equals(NOTIFICATIONS)
                || card.equals(MUSIC);
        return prefs.getBoolean(card, fallback);
    }

    static int duration(SharedPreferences prefs) {
        return prefs.getInt(DURATION, 300);
    }

    /** All cards in the chosen order; unknown names are dropped, new ones appended. */
    static List<String> order(SharedPreferences prefs) {
        List<String> order = new ArrayList<>();
        for (String card : prefs.getString(ORDER, "").split(",")) {
            if (CARDS.contains(card) && !order.contains(card)) order.add(card);
        }
        for (String card : CARDS) {
            if (!order.contains(card)) order.add(card);
        }
        return order;
    }

    static void saveOrder(SharedPreferences prefs, List<String> order) {
        prefs.edit().putString(ORDER, String.join(",", order)).apply();
    }
}
