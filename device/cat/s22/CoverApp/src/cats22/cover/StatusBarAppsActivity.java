/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cover;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.graphics.drawable.Drawable;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.preference.CheckBoxPreference;
import android.preference.PreferenceCategory;
import android.preference.PreferenceFragment;
import android.preference.PreferenceScreen;
import android.preference.SwitchPreference;

import java.text.Collator;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/** Chooses the apps that hide the status bar: all apps, or a list of installed ones. */
public class StatusBarAppsActivity extends SettingsActivity {
    @Override
    @SuppressWarnings("deprecation")
    PreferenceFragment createFragment() {
        return new AppsFragment();
    }

    private static final class App {
        final String packageName;
        final CharSequence label;
        final Drawable icon;

        App(String packageName, CharSequence label, Drawable icon) {
            this.packageName = packageName;
            this.label = label;
            this.icon = icon;
        }
    }

    @SuppressWarnings("deprecation")
    public static class AppsFragment extends PreferenceFragment {
        private final List<CheckBoxPreference> mApps = new ArrayList<>();
        private PreferenceCategory mCategory;

        @Override
        public void onCreate(Bundle savedInstanceState) {
            super.onCreate(savedInstanceState);
            getPreferenceManager().setStorageDeviceProtected();
            Context context = getActivity();
            PreferenceScreen screen = getPreferenceManager().createPreferenceScreen(context);
            setPreferenceScreen(screen);

            SwitchPreference all = new SwitchPreference(context);
            all.setKey(StatusBarPolicy.KEY_ALL);
            all.setTitle(R.string.pref_status_all);
            all.setSummary(R.string.pref_status_all_summary);
            all.setDefaultValue(false);
            all.setOnPreferenceChangeListener((p, value) -> {
                for (CheckBoxPreference app : mApps) app.setEnabled(!(Boolean) value);
                // The switch saves its value right after this returns.
                new Handler(Looper.getMainLooper()).post(
                        () -> StatusBarPolicy.apply(context.getApplicationContext()));
                return true;
            });
            screen.addPreference(all);

            mCategory = new PreferenceCategory(context);
            mCategory.setTitle(R.string.pref_status_apps_title);
            screen.addPreference(mCategory);

            Context app = context.getApplicationContext();
            Activity activity = getActivity();
            new Thread(() -> {
                List<App> installed = launchableApps(app);
                activity.runOnUiThread(() -> show(installed));
            }, "StatusBarApps").start();
        }

        private void show(List<App> installed) {
            if (!isAdded()) return;
            Context context = getActivity();
            SharedPreferences prefs = Config.prefs(context);
            boolean all = prefs.getBoolean(StatusBarPolicy.KEY_ALL, false);
            Set<String> chosen = StatusBarPolicy.packages(context);
            Set<String> present = new HashSet<>();
            for (App app : installed) {
                present.add(app.packageName);
                CheckBoxPreference box = new CheckBoxPreference(context);
                box.setPersistent(false);
                box.setTitle(app.label);
                box.setIcon(app.icon);
                box.setChecked(chosen.contains(app.packageName));
                box.setEnabled(!all);
                box.setOnPreferenceChangeListener((p, value) -> {
                    Set<String> now = StatusBarPolicy.packages(context);
                    if ((Boolean) value) now.add(app.packageName);
                    else now.remove(app.packageName);
                    prefs.edit().putStringSet(StatusBarPolicy.KEY_PKGS, now).apply();
                    StatusBarPolicy.apply(context.getApplicationContext());
                    return true;
                });
                mApps.add(box);
                mCategory.addPreference(box);
            }
            // Forget apps that were uninstalled.
            if (!present.containsAll(chosen)) {
                chosen.retainAll(present);
                prefs.edit().putStringSet(StatusBarPolicy.KEY_PKGS, chosen).apply();
                StatusBarPolicy.apply(context.getApplicationContext());
            }
        }
    }

    /** One entry per package that has a launcher icon, sorted by name. */
    private static List<App> launchableApps(Context context) {
        PackageManager pm = context.getPackageManager();
        Intent launcher = new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER);
        Map<String, App> byPackage = new HashMap<>();
        for (ResolveInfo info : pm.queryIntentActivities(launcher, 0)) {
            String name = info.activityInfo.packageName;
            if (!byPackage.containsKey(name)) {
                byPackage.put(name, new App(name, info.loadLabel(pm), info.loadIcon(pm)));
            }
        }
        List<App> apps = new ArrayList<>(byPackage.values());
        Collator collator = Collator.getInstance();
        apps.sort((a, b) -> collator.compare(a.label.toString(), b.label.toString()));
        return apps;
    }
}
