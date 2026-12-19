package cats22.cover;

import android.content.Context;
import android.content.SharedPreferences;
import android.os.SystemProperties;
import android.provider.Settings;
import android.util.Log;

import java.io.File;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;
import java.text.DateFormatSymbols;
import java.util.Locale;
import java.util.Map;

/** Settings shared with cat_s22_cover as config.txt (key=value lines), see CoverLink. */
final class Config {
    private static final String TAG = "CatS22Cover";

    private Config() {}

    /** The same device-protected file PreferenceFragment uses (see SettingsActivity). */
    static SharedPreferences prefs(Context context) {
        Context dp = context.createDeviceProtectedStorageContext();
        return dp.getSharedPreferences(context.getPackageName() + "_preferences",
                Context.MODE_PRIVATE);
    }

    static void write(Context context) {
        SharedPreferences p = prefs(context);
        // The framework checks this only for the lid wake source; power and
        // calls retain their normal wake behaviour.
        Settings.Secure.putInt(context.getContentResolver(), "cat_s22_wake_on_open",
                p.getBoolean("wake_on_open", true) ? 1 : 0);
        String keylight = p.getBoolean("keyboard_light", true) ? "1" : "0";
        if (!keylight.equals(SystemProperties.get("persist.cat.s22.keylight"))) {
            SystemProperties.set("persist.cat.s22.keylight", keylight);
        }
        String glove = p.getBoolean("glove_mode", false) ? "1" : "0";
        if (!glove.equals(SystemProperties.get("persist.cat.s22.glove"))) {
            SystemProperties.set("persist.cat.s22.glove", glove);
        }
        StringBuilder out = new StringBuilder();
        line(out, "enabled", p.getBoolean("enabled", true) ? "1" : "0");
        line(out, "timeout_s", p.getString("timeout_s", "10"));
        line(out, "show_call", p.getBoolean("show_call", true) ? "1" : "0");
        line(out, "show_missed", p.getBoolean("show_missed", true) ? "1" : "0");
        line(out, "show_sms", p.getBoolean("show_sms", true) ? "1" : "0");
        line(out, "sms_text", p.getBoolean("sms_text", false) ? "1" : "0");
        DateFormatSymbols symbols = DateFormatSymbols.getInstance(Locale.getDefault());
        String[] weekdays = symbols.getShortWeekdays();  // index 1 = Sunday
        StringBuilder days = new StringBuilder();
        for (int i = 1; i <= 7; ++i) days.append(i > 1 ? "," : "").append(clean(weekdays[i]));
        line(out, "days", days.toString());
        StringBuilder months = new StringBuilder();
        String[] shortMonths = symbols.getShortMonths();
        for (int i = 0; i < 12; ++i) months.append(i > 0 ? "," : "").append(clean(shortMonths[i]));
        line(out, "months", months.toString());
        line(out, "lbl_incoming", context.getString(R.string.cover_incoming));
        line(out, "lbl_call", context.getString(R.string.cover_call));
        line(out, "lbl_unknown", context.getString(R.string.cover_unknown));
        line(out, "lbl_no_service", context.getString(R.string.cover_no_service));
        atomicWrite(context, "config.txt", out.toString());
    }

    static void line(StringBuilder out, String key, String value) {
        out.append(key).append('=').append(value == null ? "" : oneLine(value)).append('\n');
    }

    /** A list element: one line and no commas (the list separator). */
    static String clean(String value) {
        return oneLine(value.replace(',', ' '));
    }

    /** One line, length-limited. */
    static String oneLine(String value) {
        String s = value.replace('\n', ' ').replace('\r', ' ').trim();
        return s.length() > 150 ? s.substring(0, 150) : s;
    }

    /**
     * Sends the content to cat_s22_cover and keeps a copy in the app's files
     * (write-then-rename) for debugging and the service's --preview mode. The
     * copy is readable before the first unlock, so it has no names, numbers or
     * message text.
     */
    static synchronized void atomicWrite(Context context, String name, String content) {
        CoverLink.update(name, content);
        // The wallpaper is the user's photo: keep it behind the first unlock.
        Context storage = "wallpaper.txt".equals(name)
                ? context.createCredentialProtectedStorageContext()
                : context.createDeviceProtectedStorageContext();
        File dir = storage.getFilesDir();
        File tmp = new File(dir, name + ".tmp");
        try (FileOutputStream stream = new FileOutputStream(tmp)) {
            stream.write(withoutPrivate(content).getBytes(StandardCharsets.UTF_8));
            stream.getFD().sync();
        } catch (Exception e) {
            Log.w(TAG, "write " + name, e);
            return;
        }
        if (!tmp.renameTo(new File(dir, name))) Log.w(TAG, "rename " + name + " failed");
    }

    private static String withoutPrivate(String content) {
        return content.replaceAll(
                "(?dm)^(call_name|call_number|missed_name|sms_name|sms_body)=.*$", "$1=");
    }

    static String dump(Map<String, String> values) {
        StringBuilder out = new StringBuilder();
        for (Map.Entry<String, String> e : values.entrySet()) line(out, e.getKey(), e.getValue());
        return out.toString();
    }
}
