/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cards;

import android.Manifest;
import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.content.res.TypedArray;
import android.graphics.Bitmap;
import android.graphics.Insets;
import android.graphics.drawable.BitmapDrawable;
import android.graphics.drawable.GradientDrawable;
import android.media.session.MediaController;
import android.media.session.PlaybackState;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.preference.EditTextPreference;
import android.preference.ListPreference;
import android.preference.Preference;
import android.preference.PreferenceCategory;
import android.preference.PreferenceFragment;
import android.preference.PreferenceGroup;
import android.preference.PreferenceScreen;
import android.preference.SwitchPreference;
import android.view.Gravity;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.widget.FrameLayout;
import android.widget.ImageButton;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ListView;
import android.widget.NumberPicker;
import android.widget.TextView;
import android.widget.Toast;

import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;

/**
 * One page per card: a live preview above a settings list with the card's
 * switch, state and options. The last page holds the settings for all cards.
 * Framework preferences give the look of Settings and keypad navigation.
 */
public class MainActivity extends Activity {
    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        useDarkBarIconsOnLightTheme();
        // Keep the list below the title bar, installed as a system app or not.
        View content = findViewById(android.R.id.content);
        content.setOnApplyWindowInsetsListener((v, insets) -> {
            mBars = insets.getInsets(
                    WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout()
                            | WindowInsets.Type.ime());
            applyPadding(v);
            return WindowInsets.CONSUMED;
        });
        getWindow().getDecorView().addOnLayoutChangeListener(
                (v, l, t, r, b, ol, ot, or, ob) -> applyPadding(content));
        if (state == null) {
            getFragmentManager().beginTransaction()
                    .replace(android.R.id.content, new Cards())
                    .commit();
        }
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[] {Manifest.permission.POST_NOTIFICATIONS}, 0);
        }
    }

    private Insets mBars = Insets.NONE;

    private void useDarkBarIconsOnLightTheme() {
        TypedArray a = getTheme().obtainStyledAttributes(new int[] {android.R.attr.isLightTheme});
        boolean light = a.getBoolean(0, false);
        a.recycle();
        int mask = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS
                | WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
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

    @SuppressWarnings("deprecation")
    public static class Cards extends PreferenceFragment {
        private static final String SETTINGS_PAGE = "";

        private final Handler mHandler = new Handler(Looper.getMainLooper());
        private final Renderer mRenderer = new Renderer();
        private final Runnable mFrame = this::frame;
        private ImageView mPreview;
        private LinearLayout mDots;
        private Preference mState, mNowPlaying;
        private String mPage;
        private int mScroll;

        @Override public void onCreate(Bundle state) {
            super.onCreate(state);
            mPage = state != null ? state.getString("page")
                    : Settings.order(prefs()).get(0);
            setPreferenceScreen(getPreferenceManager().createPreferenceScreen(getActivity()));
        }

        @Override public void onActivityCreated(Bundle state) {
            super.onActivityCreated(state);
            ListView list = getView().findViewById(android.R.id.list);
            list.setItemsCanFocus(true);    // the arrows in the header take the keypad
            list.setDivider(null);
            list.setSelector(R.drawable.list_focus);
            list.setDrawSelectorOnTop(true);
            list.setClipToPadding(false);
            list.setPadding(0, 0, 0, dp(12));
            list.addHeaderView(pager(), null, false);
        }

        @Override public void onSaveInstanceState(Bundle state) {
            super.onSaveInstanceState(state);
            state.putString("page", mPage);
        }

        @Override public void onResume() {
            super.onResume();
            build();
        }

        @Override public void onPause() {
            mHandler.removeCallbacks(mFrame);
            super.onPause();
        }

        private SharedPreferences prefs() {
            return Settings.prefs(getActivity());
        }

        private List<String> pages() {
            List<String> pages = Settings.order(prefs());
            pages.add(SETTINGS_PAGE);
            return pages;
        }

        /** Previous and next buttons around the preview, page dots below. */
        private View pager() {
            LinearLayout column = new LinearLayout(getActivity());
            column.setOrientation(LinearLayout.VERTICAL);
            column.setBackgroundResource(R.drawable.preview_card);
            column.setPadding(dp(8), dp(12), dp(8), dp(12));
            LinearLayout row = new LinearLayout(getActivity());
            row.setGravity(Gravity.CENTER_VERTICAL);
            arrow(row, R.drawable.ic_previous, R.string.previous, -1);
            mPreview = new ImageView(getActivity());
            row.addView(mPreview, new LinearLayout.LayoutParams(0, 240, 1));
            arrow(row, R.drawable.ic_next, R.string.next, 1);
            column.addView(row);
            mDots = new LinearLayout(getActivity());
            mDots.setGravity(Gravity.CENTER);
            column.addView(mDots, new LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT, dp(20)));
            FrameLayout frame = new FrameLayout(getActivity());
            frame.setPadding(dp(12), dp(4), dp(12), 0);
            frame.addView(column);
            return frame;
        }

        private int dp(int value) {
            return Math.round(value * getResources().getDisplayMetrics().density);
        }

        private void arrow(LinearLayout row, int icon, int description, int step) {
            ImageButton button = new ImageButton(getActivity());
            button.setImageResource(icon);
            button.setBackgroundResource(R.drawable.round_button);
            button.setContentDescription(getString(description));
            button.setOnClickListener(v -> {
                List<String> pages = pages();
                mPage = pages.get(Math.floorMod(pages.indexOf(mPage) + step, pages.size()));
                build();
            });
            LinearLayout.LayoutParams size = new LinearLayout.LayoutParams(dp(52), dp(52));
            size.setMargins(dp(4), 0, dp(4), 0);
            row.addView(button, size);
        }

        /** One dot per page; the current one is a wide pill. */
        private void dots(int count, int at) {
            mDots.removeAllViews();
            for (int i = 0; i < count; i++) {
                GradientDrawable dot = new GradientDrawable();
                dot.setCornerRadius(dp(4));
                dot.setColor(getActivity().getColor(i == at ? R.color.primary : R.color.outline));
                View view = new View(getActivity());
                view.setBackground(dot);
                LinearLayout.LayoutParams size =
                        new LinearLayout.LayoutParams(dp(i == at ? 24 : 8), dp(8));
                size.setMargins(dp(3), 0, dp(3), 0);
                mDots.addView(view, size);
            }
        }

        /** Rows of a group share one rounded container, split by thin gaps. */
        private void shape(PreferenceGroup group) {
            int count = group.getPreferenceCount();
            for (int i = 0; i < count; i++) {
                Preference row = group.getPreference(i);
                if (row instanceof PreferenceCategory) {
                    row.setLayoutResource(R.layout.pref_category);
                    shape((PreferenceGroup) row);
                    continue;
                }
                boolean first = i == 0 || !(group instanceof PreferenceCategory);
                boolean last = i == count - 1 || !(group instanceof PreferenceCategory);
                row.setLayoutResource(first && last ? R.layout.pref_single
                        : first ? R.layout.pref_top
                        : last ? R.layout.pref_bottom : R.layout.pref_middle);
                if (row instanceof SwitchPreference) {
                    row.setWidgetLayoutResource(R.layout.pref_switch);
                }
            }
        }

        /** Refills the list for the current page; the header stays. */
        private void build() {
            mHandler.removeCallbacks(mFrame);
            PreferenceScreen screen = getPreferenceScreen();
            screen.removeAll();
            mState = null;
            mNowPlaying = null;

            List<String> pages = pages();
            int at = pages.indexOf(mPage);
            dots(pages.size(), at);

            if (Notifications.sInstance == null) {
                row(screen, R.string.access, getString(R.string.access_needed),
                        () -> startActivity(new Intent(
                                android.provider.Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)));
            }
            if (CardService.sInstance == null) {
                row(screen, R.string.open_cover_settings, getString(R.string.help),
                        this::openCoverSettings);
            }
            if (mPage.equals(SETTINGS_PAGE)) {
                allCards(screen);
            } else {
                card(screen, mPage);
            }
            shape(screen);
            frame();
        }

        private void allCards(PreferenceScreen screen) {
            PreferenceCategory group = category(screen, R.string.all_cards);
            list(group, R.string.playback, R.array.modes, Settings.MODE, Settings.MODE_ONCE);
            int seconds = prefs().getInt(Settings.SECONDS, 4);
            row(group, R.string.seconds, String.valueOf(seconds), () -> seconds(seconds));
            row(group, R.string.open_cover_settings, getString(R.string.key_help),
                    this::openCoverSettings);
        }

        private static int title(String card) {
            switch (card) {
                case Settings.TIMER: return R.string.timer;
                case Settings.NOTIFICATIONS: return R.string.notifications;
                case Settings.MUSIC: return R.string.music;
                case Settings.WEATHER: return R.string.weather;
                case Settings.EMOTION: return R.string.emotion;
                default: return R.string.clock;
            }
        }

        private void card(PreferenceScreen screen, String card) {
            PreferenceCategory group = category(screen, title(card));
            SwitchPreference on = add(group, new SwitchPreference(getActivity()), title(card));
            on.setChecked(Settings.enabled(prefs(), card));
            on.setOnPreferenceChangeListener((p, value) -> {
                prefs().edit().putBoolean(card, (Boolean) value).apply();
                redraw();
                return true;
            });
            mState = on;

            switch (card) {
                case Settings.NOTIFICATIONS:
                    toggle(group, R.string.wake, Settings.WAKE, true);
                    toggle(group, R.string.all_apps, Settings.ALL_APPS, true);
                    row(group, R.string.choose_apps, getString(R.string.notifications_help),
                            this::chooseApps);
                    break;
                case Settings.TIMER:
                    timerSettings(group);
                    break;
                case Settings.MUSIC:
                    mNowPlaying = row(group, R.string.now_playing, "", null);
                    row(group, R.string.previous, null, () -> player(-1));
                    row(group, R.string.play_pause, null, () -> player(0));
                    row(group, R.string.next, getString(R.string.music_help), () -> player(1));
                    break;
                case Settings.CLOCK:
                    toggle(group, R.string.hours24, Settings.HOURS24, true);
                    toggle(group, R.string.battery, Settings.BATTERY, true);
                    toggle(group, R.string.signal, Settings.SIGNAL, false);
                    toggle(group, R.string.date, Settings.DATE, false);
                    break;
                case Settings.EMOTION:
                    list(group, R.string.emotion, R.array.faces, Settings.FACE, 1);
                    break;
                case Settings.WEATHER:
                    weather(group);
                    break;
                default:
                    break;
            }
            order(group, card);
        }

        /** One row: the card's place in the queue, chosen from a list. */
        private void order(PreferenceCategory group, String card) {
            List<String> order = Settings.order(prefs());
            int at = order.indexOf(card);
            String[] names = new String[order.size()];
            String[] places = new String[order.size()];
            for (int i = 0; i < names.length; i++) {
                names[i] = (i + 1) + ". " + getString(title(order.get(i)));
                places[i] = String.valueOf(i);
            }
            ListPreference row = add(group, new ListPreference(getActivity()), R.string.order);
            row.setDialogTitle(R.string.order_title);
            row.setEntries(names);
            row.setEntryValues(places);
            row.setValueIndex(at);
            row.setSummary(getString(R.string.order_place, at + 1, names.length));
            row.setOnPreferenceChangeListener((p, value) -> {
                order.remove(card);
                order.add(Integer.parseInt(value.toString()), card);
                Settings.saveOrder(prefs(), order);
                build();
                redraw();
                return false;    // build() has already replaced this row
            });
        }

        /** Redraws the preview and the state line. */
        private void frame() {
            SharedPreferences prefs = prefs();
            String card = mPage.equals(SETTINGS_PAGE)
                    ? Settings.order(prefs).get(0) : mPage;
            Bitmap picture = CardService.picture(getActivity(), mRenderer, card, mScroll);
            BitmapDrawable drawable = new BitmapDrawable(getResources(),
                    picture.copy(Bitmap.Config.ARGB_8888, false));
            drawable.setFilterBitmap(false);
            mPreview.setImageDrawable(drawable);
            mScroll += 2;
            if (mState != null) mState.setSummary(status(prefs, card));
            if (mNowPlaying != null) {
                Notifications listener = Notifications.sInstance;
                String title = listener == null ? null : listener.playing();
                mNowPlaying.setSummary(title == null
                        ? getString(R.string.nothing_playing) : title);
            }
            mHandler.postDelayed(mFrame, card.equals(Settings.MUSIC) ? 250 : 1000);
        }

        private String status(SharedPreferences prefs, String card) {
            if (!Settings.enabled(prefs, card)) return getString(R.string.status_off);
            CardService service = CardService.sInstance;
            if (service == null) return getString(R.string.not_chosen);
            List<String> cards = service.cards();
            int at = cards.indexOf(card);
            return at < 0 ? getString(R.string.status_waiting)
                    : getString(R.string.status_on_cover, at + 1, cards.size());
        }

        private void timerSettings(PreferenceCategory group) {
            int total = Settings.duration(prefs());
            row(group, R.string.duration, String.format(java.util.Locale.ROOT, "%d:%02d:%02d",
                    total / 3600, total / 60 % 60, total % 60), () -> duration(total));
            row(group, R.string.timer_toggle, null, () -> timer(false));
            row(group, R.string.stop_alarm, null, () -> timer(true));
            list(group, R.string.trigger, R.array.triggers, Settings.TRIGGER,
                    Settings.TRIGGER_LONG);
            toggle(group, R.string.vibrate, Settings.VIBRATE, true);
            toggle(group, R.string.keep_on, Settings.KEEP_ON, false);
        }

        private NumberPicker wheel(LinearLayout row, int label, int max, int value) {
            LinearLayout column = new LinearLayout(getActivity());
            column.setOrientation(LinearLayout.VERTICAL);
            column.setGravity(Gravity.CENTER_HORIZONTAL);
            if (label != 0) {
                TextView text = new TextView(getActivity());
                text.setText(label);
                column.addView(text);
            }
            NumberPicker wheel = new NumberPicker(getActivity());
            wheel.setMaxValue(max);
            wheel.setValue(value);
            column.addView(wheel);
            row.addView(column, new LinearLayout.LayoutParams(0,
                    LinearLayout.LayoutParams.WRAP_CONTENT, 1));
            return wheel;
        }

        private void duration(int total) {
            LinearLayout row = new LinearLayout(getActivity());
            NumberPicker hours = wheel(row, R.string.hours, 23, total / 3600);
            NumberPicker minutes = wheel(row, R.string.minutes, 59, total / 60 % 60);
            NumberPicker secs = wheel(row, R.string.secs, 59, total % 60);
            dialog(R.string.duration, row, () -> {
                // Take over a value typed into a wheel but not confirmed yet.
                row.clearFocus();
                int seconds = hours.getValue() * 3600 + minutes.getValue() * 60 + secs.getValue();
                // A zero timer would ring at once.
                prefs().edit().putInt(Settings.DURATION, Math.max(1, seconds)).apply();
            });
        }

        private void seconds(int current) {
            LinearLayout row = new LinearLayout(getActivity());
            NumberPicker wheel = wheel(row, 0, 30, current);
            wheel.setMinValue(1);
            dialog(R.string.seconds, row, () -> {
                row.clearFocus();
                prefs().edit().putInt(Settings.SECONDS, wheel.getValue()).apply();
            });
        }

        private void dialog(int title, View view, Runnable save) {
            new AlertDialog.Builder(getActivity())
                    .setTitle(title)
                    .setView(view)
                    .setNegativeButton(android.R.string.cancel, null)
                    .setPositiveButton(android.R.string.ok, (dialog, which) -> {
                        save.run();
                        if (isResumed()) build();
                        redraw();
                    })
                    .show();
        }

        private void openCoverSettings() {
            try {
                startActivity(new Intent().setClassName("cats22.cover",
                        "cats22.cover.SettingsActivity"));
            } catch (RuntimeException e) {
                toast(R.string.not_chosen);
            }
        }

        private void chooseApps() {
            PackageManager pm = getActivity().getPackageManager();
            Map<String, String> byLabel = new TreeMap<>(String.CASE_INSENSITIVE_ORDER);
            Set<String> seen = new HashSet<>();
            for (ResolveInfo info : pm.queryIntentActivities(
                    new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)) {
                String name = info.activityInfo.packageName;
                if (seen.add(name)) {
                    byLabel.put(info.loadLabel(pm) + " (" + name + ")", name);
                }
            }
            if (byLabel.isEmpty()) {
                toast(R.string.no_apps);
                return;
            }
            String[] labels = byLabel.keySet().toArray(new String[0]);
            String[] names = byLabel.values().toArray(new String[0]);
            SharedPreferences prefs = prefs();
            Set<String> chosen =
                    new HashSet<>(prefs.getStringSet(Settings.APPS, new HashSet<>()));
            boolean[] checked = new boolean[names.length];
            for (int i = 0; i < names.length; i++) checked[i] = chosen.contains(names[i]);
            new AlertDialog.Builder(getActivity())
                    .setTitle(R.string.choose_apps)
                    .setMultiChoiceItems(labels, checked, (dialog, which, on) -> {
                        if (on) chosen.add(names[which]);
                        else chosen.remove(names[which]);
                    })
                    .setNegativeButton(android.R.string.cancel, null)
                    .setPositiveButton(android.R.string.ok, (dialog, which) -> {
                        // Choosing apps means "only these".
                        prefs.edit().putStringSet(Settings.APPS, chosen)
                                .putBoolean(Settings.ALL_APPS, false).apply();
                        if (isResumed()) build();
                        redraw();
                    })
                    .show();
        }

        private void timer(boolean stop) {
            CardService service = CardService.sInstance;
            if (service == null) {
                toast(R.string.not_chosen);
            } else if (stop) {
                service.stopAlarm();
            } else {
                service.toggleTimer();
            }
        }

        private void player(int step) {
            Notifications listener = Notifications.sInstance;
            MediaController player = listener == null ? null : listener.player();
            if (player == null) {
                toast(R.string.nothing_playing);
                return;
            }
            MediaController.TransportControls controls = player.getTransportControls();
            if (step < 0) {
                controls.skipToPrevious();
            } else if (step > 0) {
                controls.skipToNext();
            } else {
                PlaybackState state = player.getPlaybackState();
                if (state != null && state.getState() == PlaybackState.STATE_PLAYING) {
                    controls.pause();
                } else {
                    controls.play();
                }
            }
        }

        private void weather(PreferenceCategory group) {
            String name = Weather.city(getActivity());
            EditTextPreference city = add(group, new EditTextPreference(getActivity()),
                    R.string.city);
            city.setDialogTitle(R.string.city);
            city.getEditText().setSingleLine(true);
            city.setText(name);
            city.setSummary(name.isEmpty() ? getString(R.string.weather_off)
                    : getString(R.string.weather_on, name));
            city.setOnPreferenceChangeListener((p, value) -> {
                String typed = value.toString().trim();
                if (!typed.isEmpty()) askCity(typed);
                return false;    // the city is stored only after consent and a lookup
            });
            row(group, R.string.forget_city, null, () -> {
                Weather.forget(getActivity());
                build();
                redraw();
            });
        }

        private void askCity(String typed) {
            new AlertDialog.Builder(getActivity())
                    .setMessage(getString(R.string.consent, typed))
                    .setNegativeButton(android.R.string.cancel, null)
                    .setPositiveButton(android.R.string.ok, (dialog, which) -> {
                        Activity activity = getActivity();
                        new Thread(() -> {
                            String found = Weather.choose(
                                    activity.getApplicationContext(), typed);
                            activity.runOnUiThread(() -> {
                                if (found == null) {
                                    Toast.makeText(activity, R.string.city_failed,
                                            Toast.LENGTH_SHORT).show();
                                    return;
                                }
                                Settings.prefs(activity).edit()
                                        .putBoolean(Settings.WEATHER, true).apply();
                                if (isResumed()) build();
                                redraw();
                            });
                        }).start();
                    })
                    .show();
        }

        private void redraw() {
            if (CardService.sInstance != null) CardService.sInstance.redraw();
        }

        private void toast(int id) {
            Toast.makeText(getActivity(), id, Toast.LENGTH_SHORT).show();
        }

        /** Adds a row whose value this class stores itself. */
        private <T extends Preference> T add(PreferenceCategory group, T row, int title) {
            row.setTitle(title);
            row.setPersistent(false);
            group.addPreference(row);
            return row;
        }

        private PreferenceCategory category(PreferenceScreen screen, int title) {
            PreferenceCategory group = new PreferenceCategory(getActivity());
            group.setTitle(title);
            screen.addPreference(group);
            return group;
        }

        private Preference row(PreferenceScreen screen, int title, CharSequence summary,
                Runnable action) {
            Preference row = plain(title, summary, action);
            screen.addPreference(row);
            return row;
        }

        private Preference row(PreferenceCategory group, int title, CharSequence summary,
                Runnable action) {
            Preference row = plain(title, summary, action);
            group.addPreference(row);
            return row;
        }

        private Preference plain(int title, CharSequence summary, Runnable action) {
            Preference row = new Preference(getActivity());
            row.setTitle(title);
            row.setSummary(summary);
            row.setPersistent(false);
            if (action != null) {
                row.setOnPreferenceClickListener(p -> {
                    action.run();
                    return true;
                });
            }
            return row;
        }

        private void toggle(PreferenceCategory group, int title, String key, boolean fallback) {
            SwitchPreference row = add(group, new SwitchPreference(getActivity()), title);
            row.setChecked(prefs().getBoolean(key, fallback));
            row.setOnPreferenceChangeListener((p, value) -> {
                prefs().edit().putBoolean(key, (Boolean) value).apply();
                redraw();
                return true;
            });
        }

        /** A list dialog whose position is the stored value. */
        private void list(PreferenceCategory group, int title, int items, String key,
                int fallback) {
            CharSequence[] names = getResources().getTextArray(items);
            String[] values = new String[names.length];
            for (int i = 0; i < values.length; i++) values[i] = String.valueOf(i);
            ListPreference row = add(group, new ListPreference(getActivity()), title);
            row.setDialogTitle(title);
            row.setEntries(names);
            row.setEntryValues(values);
            int chosen = Math.min(prefs().getInt(key, fallback), names.length - 1);
            row.setValueIndex(chosen);
            row.setSummary(names[chosen]);
            row.setOnPreferenceChangeListener((p, value) -> {
                int position = Integer.parseInt(value.toString());
                prefs().edit().putInt(key, position).apply();
                row.setSummary(names[position]);
                redraw();
                return true;
            });
        }
    }
}
