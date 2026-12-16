package cats22.cover;

import android.app.Activity;
import android.content.res.TypedArray;
import android.graphics.Insets;
import android.os.Bundle;
import android.preference.PreferenceFragment;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowInsetsController;

/** "Cover screen" settings, reachable from Settings > Display. */
public class SettingsActivity extends Activity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        useDarkBarIconsOnLightTheme();
        // Android 15+ draws apps edge to edge, and the framework action bar does
        // not push the content down: the list started under the status bar and
        // the title, hiding the first preference. Pad the content down to the
        // bottom of the action bar (or of the status bar without one).
        View content = findViewById(android.R.id.content);
        content.setOnApplyWindowInsetsListener((v, insets) -> {
            mBars = insets.getInsets(
                    WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
            applyPadding(v);
            return WindowInsets.CONSUMED;
        });
        getWindow().getDecorView().addOnLayoutChangeListener(
                (v, l, t, r, b, ol, ot, or, ob) -> applyPadding(content));
        if (savedInstanceState == null) {
            getFragmentManager().beginTransaction()
                    .replace(android.R.id.content, new SettingsFragment())
                    .commit();
        }
    }

    private Insets mBars = Insets.NONE;

    /**
     * Theme.DeviceDefault.DayNight does not ask for dark status bar icons in
     * the light theme, so the white clock and icons were hardly visible on the
     * light title bar. Follow the theme: dark icons when it is light.
     */
    private void useDarkBarIconsOnLightTheme() {
        TypedArray a = getTheme().obtainStyledAttributes(new int[] {android.R.attr.isLightTheme});
        boolean light = a.getBoolean(0, false);
        a.recycle();
        int mask = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS
                | WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
        // Window.getInsetsController() is null until the decor view exists.
        getWindow().getDecorView().getWindowInsetsController()
                .setSystemBarsAppearance(light ? mask : 0, mask);
    }

    private void applyPadding(View content) {
        int top = mBars.top;
        int id = getResources().getIdentifier("action_bar_container", "id", "android");
        View bar = id == 0 ? null : getWindow().getDecorView().findViewById(id);
        if (bar != null && bar.getVisibility() == View.VISIBLE && bar.getHeight() > 0) {
            int[] barPos = new int[2];
            int[] contentPos = new int[2];
            bar.getLocationInWindow(barPos);
            content.getLocationInWindow(contentPos);
            top = Math.max(top, barPos[1] + bar.getHeight() - contentPos[1]);
        }
        if (content.getPaddingTop() != top || content.getPaddingLeft() != mBars.left
                || content.getPaddingRight() != mBars.right
                || content.getPaddingBottom() != mBars.bottom) {
            content.setPadding(mBars.left, top, mBars.right, mBars.bottom);
        }
    }

    /** Framework preferences: Settings-like look and D-pad navigation out of the box. */
    @SuppressWarnings("deprecation")
    public static class SettingsFragment extends PreferenceFragment {
        @Override
        public void onCreate(Bundle savedInstanceState) {
            super.onCreate(savedInstanceState);
            getPreferenceManager().setStorageDeviceProtected();
            addPreferencesFromResource(R.xml.settings);
            findPreference("wallpaper").setOnPreferenceClickListener(pref -> {
                startActivityForResult(new android.content.Intent(android.content.Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(android.content.Intent.CATEGORY_OPENABLE).setType("image/*"), 128);
                return true;
            });
            findPreference("wallpaper_reset").setOnPreferenceClickListener(pref -> {
                Config.atomicWrite(getActivity(), "wallpaper.txt", "");
                return true;
            });
            GlovePreference.attach((android.preference.SwitchPreference) findPreference("glove_mode"));
        }

        @Override public void onActivityResult(int request, int result, android.content.Intent data) {
            super.onActivityResult(request, result, data);
            if (request != 128 || result != Activity.RESULT_OK || data == null || data.getData() == null) return;
            android.content.Context context = getActivity().getApplicationContext();
            new Thread(() -> {
                try { CoverWallpaper.save(context, data.getData()); }
                catch (Exception e) {
                    android.util.Log.w("CatS22Cover", "wallpaper", e);
                    new android.os.Handler(android.os.Looper.getMainLooper()).post(() ->
                            android.widget.Toast.makeText(context, R.string.wallpaper_failed,
                                    android.widget.Toast.LENGTH_LONG).show());
                }
            }, "CoverWallpaper").start();
        }
    }
}
