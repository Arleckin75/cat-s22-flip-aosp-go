package cats22.cover;

import android.content.BroadcastReceiver;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Context;
import android.content.ComponentName;
import android.app.NotificationManager;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.net.Uri;
import android.os.Process;
import android.os.SystemProperties;
import android.provider.Settings;
import android.provider.Telephony;
import android.util.Log;

/**
 * Settings and permission defaults for this phone, applied after every boot
 * (formerly cat-s22-settings.sh, which ran as root). The platform certificate
 * gives the app WRITE_SECURE_SETTINGS, GRANT_RUNTIME_PERMISSIONS and
 * BIND_WALLPAPER (the launcher's grid_control provider).
 */
public final class DeviceDefaults extends BroadcastReceiver {
    private static final String TAG = "CatS22Cover";
    private static final String PREFS = "device_defaults";
    private static final String KEY_UI_DEFAULTS = "ui_defaults";
    private static final String GRID = "content://com.android.launcher3.grid_control/";
    private static final String SMS_APP = "com.android.messaging";

    @Override
    public void onReceive(Context context, Intent intent) {
        if (!Intent.ACTION_BOOT_COMPLETED.equals(intent.getAction())) return;
        Context app = context.getApplicationContext();
        // The launcher may need a few seconds; the process is persistent, so
        // the work does not hold the broadcast.
        new Thread(() -> apply(app), "DeviceDefaults").start();
    }

    private static void apply(Context c) {
        ContentResolver cr = c.getContentResolver();
        // Power key during a call: 2 = hang up.
        Settings.Secure.putInt(cr, "incall_power_button_behavior", 2);
        applyUiDefaultsOnce(c, cr);
        grantSmsPermissions(c);
        SharedPreferences defaults = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        if (!defaults.getBoolean("cover_alarm_access", false)) {
            // Built-in, platform-signed companion. Apply once; later user
            // revocation in Notification access must remain effective.
            try {
                c.getSystemService(NotificationManager.class).setNotificationListenerAccessGranted(
                        new ComponentName(c, CoverNotifications.class), true);
                defaults.edit().putBoolean("cover_alarm_access", true).apply();
            } catch (RuntimeException e) {
                Log.w(TAG, "cover alarm notification access", e);
            }
        }
    }

    /**
     * One-time UI defaults for the 480x640 screen, so the user's own later
     * choices are kept. Builds before 2026-12-03 recorded them in
     * persist.cat.s22.ui_defaults.
     */
    private static void applyUiDefaultsOnce(Context c, ContentResolver cr) {
        SharedPreferences prefs = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        if (prefs.getBoolean(KEY_UI_DEFAULTS, false)) return;
        if ("1".equals(SystemProperties.get("persist.cat.s22.ui_defaults"))) {
            prefs.edit().putBoolean(KEY_UI_DEFAULTS, true).apply();
            return;
        }
        // Single-line lock screen clock; the two-line clock fills half the screen.
        Settings.Secure.putInt(cr, "lockscreen_use_double_line_clock", 0);
        // 4x4 home grid instead of the 3x3 the launcher picks for this size.
        // The launcher provider may not be up yet right after boot; retry briefly.
        for (int attempt = 0; attempt < 10; attempt++) {
            try (Cursor cursor = cr.query(Uri.parse(GRID + "list_options"),
                    null, null, null, null)) {
                if (cursor != null) {
                    ContentValues values = new ContentValues();
                    values.put("name", "4_by_4");
                    cr.update(Uri.parse(GRID + "default_grid"), values, null, null);
                    prefs.edit().putBoolean(KEY_UI_DEFAULTS, true).apply();
                    Log.i(TAG, "UI defaults applied");
                    return;
                }
            } catch (RuntimeException e) {
                Log.i(TAG, "launcher grid: " + e.getMessage());
            }
            try {
                Thread.sleep(3000);
            } catch (InterruptedException e) {
                return;
            }
        }
        Log.w(TAG, "launcher grid not set; retrying on next boot");
    }

    /**
     * The default SMS app needs RECEIVE_WAP_PUSH and READ_CELL_BROADCASTS, or
     * SmsApplication stops treating it as default and SMS cannot be sent. The
     * SMS role grants them on a first install, but not after an update to a
     * build that newly requests them (GitHub issue #1). Grant them to the role
     * holder if missing; a user who picked another SMS app is left alone.
     */
    private static void grantSmsPermissions(Context c) {
        if (!SMS_APP.equals(Telephony.Sms.getDefaultSmsPackage(c))) return;
        PackageManager pm = c.getPackageManager();
        for (String perm : new String[] {
                "android.permission.RECEIVE_WAP_PUSH",
                "android.permission.READ_CELL_BROADCASTS"}) {
            if (pm.checkPermission(perm, SMS_APP) == PackageManager.PERMISSION_GRANTED) continue;
            try {
                pm.grantRuntimePermission(SMS_APP, perm, Process.myUserHandle());
                Log.i(TAG, "granted " + perm + " to " + SMS_APP);
            } catch (RuntimeException e) {
                Log.w(TAG, "grant " + perm + ": " + e.getMessage());
            }
        }
    }
}
