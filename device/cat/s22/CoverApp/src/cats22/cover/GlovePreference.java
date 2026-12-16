/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cover;

import android.os.Handler;
import android.os.Looper;
import android.os.SystemProperties;
import android.preference.SwitchPreference;
import java.io.File;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;

/** Show an enabled switch only after the driver acknowledges the request. */
final class GlovePreference {
    private static final File NODE = new File("/sys/bus/i2c/devices/3-002e/glove_mode");
    private static final String PROPERTY = "persist.cat.s22.glove";

    private static boolean read() throws Exception {
        return "1".equals(new String(Files.readAllBytes(NODE.toPath()),
                StandardCharsets.US_ASCII).trim());
    }

    static void attach(SwitchPreference preference) {
        if (!NODE.exists()) {
            preference.setEnabled(false);
            preference.setSummary(R.string.pref_glove_kernel_required);
            return;
        }
        try { preference.setChecked(read()); }
        catch (Exception e) {
            preference.setEnabled(false);
            preference.setSummary(R.string.pref_glove_failed);
            return;
        }
        preference.setOnPreferenceChangeListener((p, value) -> {
            boolean desired = (Boolean) value;
            boolean previous = preference.isChecked();
            preference.setEnabled(false);
            new Thread(() -> {
                boolean success = false;
                try {
                    SystemProperties.set(PROPERTY, desired ? "1" : "0");
                    for (int attempt = 0; attempt < 10; ++attempt) {
                        Thread.sleep(100);
                        if (read() == desired) { success = true; break; }
                    }
                } catch (Exception ignored) { }
                if (!success) {
                    try { SystemProperties.set(PROPERTY, previous ? "1" : "0"); }
                    catch (RuntimeException ignored) { }
                }
                final boolean accepted = success;
                new Handler(Looper.getMainLooper()).post(() -> {
                    if (accepted) preference.setChecked(desired);
                    preference.setEnabled(true);
                    preference.setSummary(accepted ? R.string.pref_glove_mode_summary
                            : R.string.pref_glove_failed);
                });
            }, "GloveMode").start();
            return false;
        });
    }
}
