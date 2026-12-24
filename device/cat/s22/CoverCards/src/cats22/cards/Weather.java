/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cards;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;
import java.util.Locale;

/**
 * One weather mark from Open-Meteo (CC BY 4.0). Nothing is sent until the
 * user has entered a city and agreed; only the city name and its coordinates
 * leave the phone. All methods that use the network must not run on the main
 * thread.
 */
final class Weather {
    static final int SUN = 0, MOON = 1, PARTLY = 2, CLOUD = 3, RAIN = 4, SNOW = 5, STORM = 6;
    private static final long FRESH_MS = 30 * 60_000L;
    private static final long STALE_MS = 3 * 3600_000L;
    private static final long RETRY_MS = 5 * 60_000L;

    private static boolean sLoading;
    private static long sTried;

    private Weather() {}

    private static SharedPreferences prefs(Context context) {
        return context.getSharedPreferences("weather", Context.MODE_PRIVATE);
    }

    /** The city the user agreed to send, or "". */
    static String city(Context context) {
        return prefs(context).getString("city", "");
    }

    /** The mark to show, or -1 when there is no recent answer. */
    static int mark(Context context) {
        SharedPreferences prefs = prefs(context);
        long age = System.currentTimeMillis() - prefs.getLong("time", 0);
        return age >= 0 && age < STALE_MS ? prefs.getInt("mark", -1) : -1;
    }

    static void forget(Context context) {
        prefs(context).edit().clear().apply();
    }

    /** Looks the city up and stores it. Returns the name found, or null. */
    static String choose(Context context, String name) {
        try {
            JSONObject answer = get("https://geocoding-api.open-meteo.com/v1/search?count=1&name="
                    + URLEncoder.encode(name, "UTF-8"));
            if (answer.optJSONArray("results") == null) return null;
            JSONObject found = answer.getJSONArray("results").getJSONObject(0);
            prefs(context).edit().clear()
                    .putString("city", found.getString("name"))
                    .putString("lat", String.format(Locale.ROOT, "%.2f", found.getDouble("latitude")))
                    .putString("lon", String.format(Locale.ROOT, "%.2f", found.getDouble("longitude")))
                    .apply();
            load(context);
            return found.getString("name");
        } catch (IOException | JSONException e) {
            return null;
        }
    }

    /** Fetches in the background when the stored answer is old; then runs done. */
    static synchronized void refresh(Context context, Runnable done) {
        SharedPreferences prefs = prefs(context);
        long now = System.currentTimeMillis();
        if (sLoading || city(context).isEmpty() || now - prefs.getLong("time", 0) < FRESH_MS
                || now - sTried < RETRY_MS) {
            return;
        }
        sLoading = true;
        sTried = now;
        Context app = context.getApplicationContext();
        new Thread(() -> {
            boolean ok = load(app);
            synchronized (Weather.class) {
                sLoading = false;
            }
            if (ok) done.run();
        }).start();
    }

    private static boolean load(Context context) {
        SharedPreferences prefs = prefs(context);
        String city = city(context);
        try {
            JSONObject current = get("https://api.open-meteo.com/v1/forecast?current=weather_code,is_day"
                    + "&latitude=" + prefs.getString("lat", "")
                    + "&longitude=" + prefs.getString("lon", ""))
                    .getJSONObject("current");
            // The city may have been changed or removed while we were waiting.
            if (!city.equals(city(context))) return false;
            prefs.edit()
                    .putInt("mark", markFor(current.getInt("weather_code"),
                            current.getInt("is_day") != 0))
                    .putLong("time", System.currentTimeMillis())
                    .apply();
            return true;
        } catch (IOException | JSONException e) {
            return false;
        }
    }

    /** WMO weather codes. */
    private static int markFor(int code, boolean day) {
        if (code >= 95) return STORM;
        if (code >= 71 && code <= 77 || code == 85 || code == 86) return SNOW;
        if (code >= 51) return RAIN;
        if (code == 3 || code == 45 || code == 48) return CLOUD;
        if (code == 2) return PARTLY;
        return day ? SUN : MOON;
    }

    private static JSONObject get(String address) throws IOException, JSONException {
        HttpURLConnection connection = (HttpURLConnection) new URL(address).openConnection();
        connection.setConnectTimeout(10_000);
        connection.setReadTimeout(10_000);
        try (InputStream in = connection.getInputStream()) {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buffer = new byte[4096];
            for (int n; (n = in.read(buffer)) > 0 && out.size() < 65536; ) out.write(buffer, 0, n);
            return new JSONObject(out.toString("UTF-8"));
        } finally {
            connection.disconnect();
        }
    }
}
