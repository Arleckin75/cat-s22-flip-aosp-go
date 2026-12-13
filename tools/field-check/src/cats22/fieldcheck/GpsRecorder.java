// Copyright 2026 The CAT S22 Flip AOSP Go project
// SPDX-License-Identifier: Apache-2.0
package cats22.fieldcheck;

import android.Manifest;
import android.app.*;
import android.content.*;
import android.content.pm.PackageManager;
import android.location.*;
import android.os.*;
import org.json.*;
import java.io.*;
import java.util.Locale;

/** Local-only GNSS session. Every event is flushed; all durations use elapsed time. */
public final class GpsRecorder extends Service implements LocationListener {
    static GpsRecorder active;
    static String lastStatus = "Запись не идёт";
    static final String STOP = "cats22.fieldcheck.STOP";
    LocationManager manager;
    PowerManager.WakeLock wake;
    BufferedWriter output;
    long started, firstFix = -1, lastFix = -1, lastSatLog;
    int fixes, satellites, used;
    float bestSignal, distance;
    Location previous, latest;
    String filename;
    final Handler handler = new Handler(Looper.getMainLooper());
    final Runnable limit = () -> stopSession("Остановлено: предел 30 минут");
    final Runnable heartbeat = new Runnable() {
        @Override public void run() {
            if (output == null) return;
            JSONObject o = json("fixes", fixes);
            put(o, "satellites", satellites); put(o, "used", used);
            put(o, "screen_on", getSystemService(PowerManager.class).isInteractive());
            Intent battery = registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
            if (battery != null) put(o, "power_plugged", battery.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0));
            event("heartbeat", o);
            if (output != null) handler.postDelayed(this, 5000);
        }
    };
    final GnssStatus.Callback status = new GnssStatus.Callback() {
        @Override public void onStarted() { event("gnss_started", new JSONObject()); }
        @Override public void onStopped() { event("gnss_stopped", new JSONObject()); }
        @Override public void onFirstFix(int ms) {
            event("hal_first_fix", json("ttff_ms", ms));
        }
        @Override public void onSatelliteStatusChanged(GnssStatus s) {
            satellites = s.getSatelliteCount(); used = 0; bestSignal = 0;
            JSONArray entries = new JSONArray();
            for (int i = 0; i < satellites; i++) {
                if (s.usedInFix(i)) used++;
                bestSignal = Math.max(bestSignal, s.getCn0DbHz(i));
                JSONObject entry = json("svid", s.getSvid(i));
                put(entry, "constellation", s.getConstellationType(i));
                put(entry, "cn0_dbhz", s.getCn0DbHz(i));
                put(entry, "used", s.usedInFix(i));
                put(entry, "elevation_deg", s.getElevationDegrees(i));
                put(entry, "azimuth_deg", s.getAzimuthDegrees(i));
                entries.put(entry);
            }
            long now = SystemClock.elapsedRealtime();
            if (now - lastSatLog >= 1000) {
                JSONObject data = json("visible", satellites);
                put(data, "used", used); put(data, "satellites", entries);
                event("satellites", data); lastSatLog = now;
            }
        }
    };

    static JSONObject json(String key, Object value) {
        JSONObject o = new JSONObject(); put(o, key, value); return o;
    }
    static void put(JSONObject o, String key, Object value) {
        try { o.put(key, value); } catch (JSONException e) { throw new IllegalArgumentException(e); }
    }
    @Override public IBinder onBind(Intent intent) { return null; }
    @Override public int onStartCommand(Intent intent, int flags, int id) {
        if (intent != null && STOP.equals(intent.getAction())) {
            stopSession("Запись остановлена"); return START_NOT_STICKY;
        }
        if (active == this) return START_NOT_STICKY;
        try {
            if (checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED)
                throw new IllegalStateException("Нет точного доступа к местоположению");
            manager = getSystemService(LocationManager.class);
            if (!manager.isProviderEnabled(LocationManager.GPS_PROVIDER))
                throw new IllegalStateException("Включи местоположение в настройках");
            getSystemService(NotificationManager.class).createNotificationChannel(
                new NotificationChannel("gps", "Запись GPS", NotificationManager.IMPORTANCE_LOW));
            Intent open = new Intent(this, MainActivity.class);
            PendingIntent show = PendingIntent.getActivity(this, 0, open, PendingIntent.FLAG_IMMUTABLE);
            PendingIntent stop = PendingIntent.getService(this, 1, new Intent(this, GpsRecorder.class).setAction(STOP), PendingIntent.FLAG_IMMUTABLE);
            Notification note = new Notification.Builder(this, "gps")
                .setSmallIcon(android.R.drawable.ic_menu_mylocation).setContentTitle("Идёт запись GPS")
                .setContentText("Работает без USB, до 30 минут").setOngoing(true).setContentIntent(show)
                .addAction(new Notification.Action.Builder(null, "Остановить", stop).build()).build();
            startForeground(17, note);
            started = SystemClock.elapsedRealtime();
            filename = "gps-" + System.currentTimeMillis() + "-" + started + ".jsonl";
            File dir = new File(getExternalFilesDir(null), "sessions");
            if (!dir.isDirectory() && !dir.mkdirs()) throw new IOException("Не удалось создать журнал");
            output = new BufferedWriter(new OutputStreamWriter(new FileOutputStream(new File(dir, filename)), "UTF-8"));
            getSharedPreferences("state", 0).edit().putString("last_gps_file", filename).apply();
            active = this;
            event("start", json("limit_minutes", 30));
            wake = getSystemService(PowerManager.class).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "cats22:fieldgps");
            wake.acquire(31 * 60 * 1000L);
            manager.registerGnssStatusCallback(status, handler);
            manager.requestLocationUpdates(LocationManager.GPS_PROVIDER, 1000, 0, this, Looper.getMainLooper());
            handler.postDelayed(limit, 30 * 60 * 1000L);
            handler.post(heartbeat);
            lastStatus = "Запись GPS идёт";
        } catch (Exception e) {
            stopSession("Ошибка: " + e.getMessage());
        }
        return START_NOT_STICKY;
    }
    @Override public void onLocationChanged(Location location) {
        if (!LocationManager.GPS_PROVIDER.equals(location.getProvider())) return;
        long now = SystemClock.elapsedRealtime();
        if (location.isMock()) { event("mock_ignored", new JSONObject()); return; }
        if (firstFix < 0) firstFix = now - started;
        lastFix = now; fixes++; latest = new Location(location);
        if (previous != null) distance += previous.distanceTo(location);
        previous = new Location(location);
        JSONObject o = json("latitude", location.getLatitude());
        put(o, "longitude", location.getLongitude()); put(o, "accuracy_m", location.getAccuracy());
        put(o, "location_wall_ms", location.getTime()); put(o, "location_elapsed_ns", location.getElapsedRealtimeNanos());
        if (location.hasAltitude()) put(o, "altitude_m", location.getAltitude());
        if (location.hasSpeed()) put(o, "speed_mps", location.getSpeed());
        if (location.hasBearing()) put(o, "bearing_deg", location.getBearing());
        event("fix", o);
    }
    @Override public void onProviderDisabled(String provider) { event("provider_disabled", json("provider", provider)); }
    @Override public void onProviderEnabled(String provider) { event("provider_enabled", json("provider", provider)); }
    @Override public void onStatusChanged(String provider, int status, Bundle extras) {}
    void event(String type, JSONObject o) {
        if (output == null) return;
        put(o, "event", type); put(o, "wall_ms", System.currentTimeMillis());
        put(o, "elapsed_ms", SystemClock.elapsedRealtime());
        try { output.write(o.toString()); output.newLine(); output.flush(); }
        catch (IOException e) { stopSession("Ошибка записи журнала: " + e.getMessage()); }
    }
    String summary() {
        long now = SystemClock.elapsedRealtime();
        String s = "ЗАПИСЬ ИДЁТ · " + ((now - started) / 1000) + " с\n"
            + "Спутники: " + satellites + " · в решении: " + used + "\n"
            + String.format(Locale.US, "Сильнейший сигнал: %.1f dB-Hz\n", bestSignal)
            + "Координат получено: " + fixes + "\n";
        if (latest == null) s += "Ожидаем координаты под открытым небом…";
        else s += String.format(Locale.US, "%.6f, %.6f\nТочность: ±%.1f м\nПоследнее обновление: %d с назад\nПервое положение: %.1f с\nПуть с погрешностью GPS: %.0f м",
            latest.getLatitude(), latest.getLongitude(), latest.getAccuracy(), (now-lastFix)/1000, firstFix/1000f, distance);
        return s;
    }
    void stopSession(String reason) {
        // Close before teardown; avoid recursively logging an I/O failure.
        BufferedWriter closing = output; output = null;
        if (closing != null) {
            try {
                JSONObject end = json("event", "stop"); put(end, "reason", reason);
                put(end, "elapsed_ms", SystemClock.elapsedRealtime()); put(end, "fixes", fixes);
                closing.write(end.toString()); closing.newLine(); closing.close();
            } catch (IOException ignored) {}
        }
        lastStatus = reason + "\nКоординат: " + fixes + ". Журнал сохранён.";
        getSharedPreferences("state", 0).edit().putString("last_status", lastStatus).apply();
        handler.removeCallbacks(limit);
        handler.removeCallbacks(heartbeat);
        if (manager != null) { manager.removeUpdates(this); manager.unregisterGnssStatusCallback(status); }
        if (wake != null && wake.isHeld()) wake.release();
        if (active == this) active = null;
        stopForeground(STOP_FOREGROUND_REMOVE); stopSelf();
    }
    @Override public void onDestroy() {
        if (active == this || output != null) stopSession("Служба остановлена");
        super.onDestroy();
    }
}
