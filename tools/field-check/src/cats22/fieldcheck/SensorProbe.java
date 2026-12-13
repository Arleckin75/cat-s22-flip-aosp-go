// Copyright 2026 The CAT S22 Flip AOSP Go project
// SPDX-License-Identifier: Apache-2.0
package cats22.fieldcheck;

import android.app.*;
import android.content.*;
import android.hardware.*;
import android.os.*;
import android.view.WindowManager;
import java.io.*;
import java.util.*;
import org.json.*;

/** Bounded subscriptions on a stationary phone. No injected or simulated events. */
public final class SensorProbe extends Instrumentation {
    final Object lock = new Object();
    final Map<Sensor, JSONObject> records = new LinkedHashMap<>();
    SensorManager manager;
    BufferedWriter output;
    Activity activity;
    final Map<Sensor, TriggerEventListener> triggers = new HashMap<>();
    void sample(Sensor sensor, float[] values, long timestamp, int accuracy) {
        synchronized (lock) {
            JSONObject r = records.get(sensor);
            if (r == null || output == null) return;
            int count = r.optInt("count") + 1;
            GpsRecorder.put(r, "count", count);
            GpsRecorder.put(r, "last_timestamp_ns", timestamp);
            if (count == 1) GpsRecorder.put(r, "first_timestamp_ns", timestamp);
            GpsRecorder.put(r, "last_accuracy_code", accuracy);
            JSONArray array = new JSONArray();
            for (float v : values) array.put(Float.isFinite(v) ? v : JSONObject.NULL);
            GpsRecorder.put(r, "last_values", array);
            JSONObject line = GpsRecorder.json("event", "sensor");
            GpsRecorder.put(line, "index", r.optInt("index"));
            GpsRecorder.put(line, "timestamp_ns", timestamp);
            GpsRecorder.put(line, "values", array);
            GpsRecorder.put(line, "accuracy_code", accuracy);
            try { output.write(line.toString()); output.newLine(); output.flush(); }
            catch (IOException e) { GpsRecorder.put(r, "log_error", e.toString()); }
        }
    }
    final SensorEventListener listener = new SensorEventListener() {
        @Override public void onSensorChanged(SensorEvent event) {
            sample(event.sensor, event.values, event.timestamp, event.accuracy);
        }
        @Override public void onAccuracyChanged(Sensor sensor, int accuracy) {}
    };
    @Override public void onCreate(Bundle arguments) { super.onCreate(arguments); start(); }
    @Override public void onStart() {
        HandlerThread thread = new HandlerThread("stationary-sensors");
        thread.start();
        File directory = new File(getTargetContext().getExternalFilesDir(null), "stationary-probe");
        Bundle completion = new Bundle();
        int completionCode = Activity.RESULT_CANCELED;
        try {
            if (!directory.isDirectory() && !directory.mkdirs()) throw new IOException("Cannot create probe directory");
            // Foreground activity keeps Android's normal sensor access available.
            activity = startActivitySync(new Intent(getTargetContext(), MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
            runOnMainSync(() -> activity.getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON));
            manager = getTargetContext().getSystemService(SensorManager.class);
            output = new BufferedWriter(new OutputStreamWriter(new FileOutputStream(new File(directory, "events.jsonl")), "UTF-8"));
            int index = 0;
            for (Sensor sensor : manager.getSensorList(Sensor.TYPE_ALL)) {
                JSONObject r = GpsRecorder.json("index", ++index);
                GpsRecorder.put(r, "name", sensor.getName()); GpsRecorder.put(r, "type", sensor.getStringType());
                GpsRecorder.put(r, "vendor", sensor.getVendor()); GpsRecorder.put(r, "wakeup", sensor.isWakeUpSensor());
                GpsRecorder.put(r, "reporting_mode", sensor.getReportingMode()); GpsRecorder.put(r, "count", 0);
                synchronized (lock) { records.put(sensor, r); }
                try {
                    boolean accepted;
                    if (sensor.getReportingMode() == Sensor.REPORTING_MODE_ONE_SHOT) {
                        TriggerEventListener trigger = new TriggerEventListener() {
                            @Override public void onTrigger(TriggerEvent e) { sample(e.sensor, e.values, e.timestamp, -1); }
                        };
                        triggers.put(sensor, trigger);
                        accepted = manager.requestTriggerSensor(trigger, sensor);
                    } else accepted = manager.registerListener(listener, sensor, 200000, new Handler(thread.getLooper()));
                    synchronized (lock) { GpsRecorder.put(r, "accepted", accepted); }
                } catch (Exception e) {
                    synchronized (lock) { GpsRecorder.put(r, "accepted", false); GpsRecorder.put(r, "error", e.toString()); }
                }
            }
            long start = SystemClock.elapsedRealtime();
            for (int tick = 0; tick < 6; tick++) {
                Thread.sleep(2000);
                Bundle progress = new Bundle();
                synchronized (lock) {
                    int withEvents = 0;
                    for (JSONObject r : records.values()) if (r.optInt("count") > 0) withEvents++;
                    progress.putString("stream", "elapsed_ms=" + (SystemClock.elapsedRealtime()-start)
                        + " subscribed=" + records.size() + " with_events=" + withEvents + "\n");
                }
                sendStatus(0, progress);
            }
            manager.unregisterListener(listener);
            for (Map.Entry<Sensor, TriggerEventListener> entry : triggers.entrySet()) manager.cancelTriggerSensor(entry.getValue(), entry.getKey());
            synchronized (lock) {
                output.close(); output = null;
                JSONArray results = new JSONArray();
                for (JSONObject r : records.values()) {
                    GpsRecorder.put(r, "status", !r.optBoolean("accepted") ? "registration_failed"
                        : r.optInt("count") > 0 ? "events_received" : "subscribed_no_event");
                    results.put(r);
                }
                JSONObject report = GpsRecorder.json("stationary", true);
                GpsRecorder.put(report, "duration_ms", SystemClock.elapsedRealtime()-start);
                GpsRecorder.put(report, "sensors", results);
                try (Writer writer = new OutputStreamWriter(new FileOutputStream(new File(directory, "result.json")), "UTF-8")) { writer.write(report.toString(2)); }
            }
            completion.putString("stream", "Stationary probe complete; no physical response claimed.\n");
            completionCode = Activity.RESULT_OK;
        } catch (Exception e) {
            completion.putString("stream", e.toString());
        } finally {
            if (manager != null) {
                manager.unregisterListener(listener);
                for (Map.Entry<Sensor, TriggerEventListener> e : triggers.entrySet()) manager.cancelTriggerSensor(e.getValue(), e.getKey());
            }
            synchronized (lock) { if (output != null) try { output.close(); } catch (IOException ignored) {} output = null; }
            if (activity != null) runOnMainSync(() -> activity.finish());
            thread.quitSafely();
        }
        finish(completionCode, completion);
    }
}
