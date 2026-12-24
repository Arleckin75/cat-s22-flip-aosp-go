/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cards;

import android.Manifest;
import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.graphics.Bitmap;
import android.graphics.drawable.BitmapDrawable;
import android.media.session.MediaController;
import android.media.session.PlaybackState;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.View;
import android.widget.AdapterView;
import android.widget.ArrayAdapter;
import android.widget.Button;
import android.widget.EditText;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.NumberPicker;
import android.widget.ScrollView;
import android.widget.Spinner;
import android.widget.Switch;
import android.widget.TextView;
import android.widget.Toast;

import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;

/**
 * One page per card: a live preview, the card's switch and state, and its own
 * settings. The last page holds the settings for all cards. Works with the
 * keypad.
 */
public class MainActivity extends Activity {
    private static final String SETTINGS_PAGE = "";

    private final Handler mHandler = new Handler(Looper.getMainLooper());
    private final Renderer mRenderer = new Renderer();
    private final Runnable mFrame = this::frame;
    private LinearLayout mList;
    private ImageView mPreview;
    private TextView mStatus, mNowPlaying;
    private Button mBack, mForward;
    private String mPage;
    private int mScroll;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        mPage = state != null ? state.getString("page")
                : Settings.order(Settings.prefs(this)).get(0);
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[] {Manifest.permission.POST_NOTIFICATIONS}, 0);
        }
    }

    @Override protected void onSaveInstanceState(Bundle state) {
        super.onSaveInstanceState(state);
        state.putString("page", mPage);
    }

    @Override protected void onResume() {
        super.onResume();
        build();
    }

    @Override protected void onPause() {
        mHandler.removeCallbacks(mFrame);
        super.onPause();
    }

    private List<String> pages() {
        List<String> pages = Settings.order(Settings.prefs(this));
        pages.add(SETTINGS_PAGE);
        return pages;
    }

    private void build() {
        mHandler.removeCallbacks(mFrame);
        mList = column();
        ScrollView scroll = new ScrollView(this);
        scroll.setFitsSystemWindows(true);
        scroll.addView(mList);
        setContentView(scroll);
        mStatus = null;
        mNowPlaying = null;

        if (Notifications.sInstance == null) {
            text(R.string.access_needed);
            button(R.string.access, v -> startActivity(
                    new Intent(android.provider.Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)));
        }
        if (CardService.sInstance == null) {
            text(R.string.help);
            button(R.string.open_cover_settings, v -> openCoverSettings());
        }
        pager();
        SharedPreferences prefs = Settings.prefs(this);
        if (mPage.equals(SETTINGS_PAGE)) {
            header(R.string.all_cards);
            text(R.string.playback);
            spinner(R.array.modes, Settings.MODE, Settings.MODE_ONCE);
            number(R.string.seconds, Settings.SECONDS, 4, 1, 30);
            text(R.string.key_help);
            button(R.string.open_cover_settings, v -> openCoverSettings());
        } else {
            card(prefs, mPage);
        }
        frame();
    }

    /** Previous and next buttons around the preview. */
    private void pager() {
        LinearLayout row = new LinearLayout(this);
        row.setGravity(Gravity.CENTER_VERTICAL);
        mBack = arrow(row, "◄", R.string.previous, -1);
        mPreview = new ImageView(this);
        row.addView(mPreview, new LinearLayout.LayoutParams(0, 300, 1));
        mForward = arrow(row, "►", R.string.next, 1);
        mList.addView(row);
        List<String> pages = pages();
        int at = pages.indexOf(mPage);
        StringBuilder dots = new StringBuilder();
        for (int i = 0; i < pages.size(); i++) dots.append(i == at ? "●" : "○");
        TextView view = text(R.string.preview);
        view.setText(dots);
        view.setGravity(Gravity.CENTER);
    }

    private Button arrow(LinearLayout row, String label, int description, int step) {
        Button button = new Button(this);
        button.setText(label);
        button.setContentDescription(getString(description));
        button.setOnClickListener(v -> {
            List<String> pages = pages();
            mPage = pages.get(Math.floorMod(pages.indexOf(mPage) + step, pages.size()));
            build();
            (step < 0 ? mBack : mForward).requestFocus();
        });
        row.addView(button, new LinearLayout.LayoutParams(88,
                LinearLayout.LayoutParams.WRAP_CONTENT));
        return button;
    }

    private void card(SharedPreferences prefs, String card) {
        Switch on = new Switch(this);
        on.setText(getResources().getIdentifier(card, "string", getPackageName()));
        on.setTextSize(20);
        on.setPadding(16, 12, 16, 4);
        on.setChecked(Settings.enabled(prefs, card));
        on.setOnCheckedChangeListener((v, value) -> {
            prefs.edit().putBoolean(card, value).apply();
            redraw();
        });
        mList.addView(on);
        mStatus = text(R.string.preview);

        switch (card) {
            case Settings.NOTIFICATIONS:
                toggle(R.string.wake, Settings.WAKE, true);
                toggle(R.string.all_apps, Settings.ALL_APPS, true);
                button(R.string.choose_apps, v -> chooseApps());
                text(R.string.notifications_help);
                break;
            case Settings.TIMER:
                timerSettings(prefs);
                break;
            case Settings.MUSIC:
                mNowPlaying = text(R.string.now_playing);
                LinearLayout player = new LinearLayout(this);
                playerButton(player, R.string.previous, -1);
                playerButton(player, R.string.play_pause, 0);
                playerButton(player, R.string.next, 1);
                mList.addView(player);
                text(R.string.music_help);
                break;
            case Settings.CLOCK:
                toggle(R.string.hours24, Settings.HOURS24, true);
                toggle(R.string.battery, Settings.BATTERY, true);
                toggle(R.string.signal, Settings.SIGNAL, false);
                toggle(R.string.date, Settings.DATE, false);
                break;
            case Settings.EMOTION:
                spinner(R.array.faces, Settings.FACE, 1);
                break;
            case Settings.WEATHER:
                weather();
                break;
            default:
                break;
        }
        LinearLayout order = new LinearLayout(this);
        orderButton(order, R.string.earlier, card, -1);
        orderButton(order, R.string.later, card, 1);
        mList.addView(order);
    }

    private void orderButton(LinearLayout row, int label, String card, int step) {
        List<String> order = Settings.order(Settings.prefs(this));
        int to = order.indexOf(card) + step;
        Button button = new Button(this);
        button.setText(label);
        button.setEnabled(to >= 0 && to < order.size());
        button.setOnClickListener(v -> {
            Collections.swap(order, to - step, to);
            Settings.saveOrder(Settings.prefs(this), order);
            build();
            redraw();
        });
        row.addView(button, new LinearLayout.LayoutParams(0,
                LinearLayout.LayoutParams.WRAP_CONTENT, 1));
    }

    /** Redraws the preview and the state line. */
    private void frame() {
        SharedPreferences prefs = Settings.prefs(this);
        String card = mPage.equals(SETTINGS_PAGE)
                ? Settings.order(prefs).get(0) : mPage;
        Bitmap picture = CardService.picture(this, mRenderer, card, mScroll);
        BitmapDrawable drawable = new BitmapDrawable(getResources(),
                picture.copy(Bitmap.Config.ARGB_8888, false));
        drawable.setFilterBitmap(false);
        mPreview.setImageDrawable(drawable);
        mScroll += 2;
        if (mStatus != null) mStatus.setText(status(prefs, card));
        if (mNowPlaying != null) {
            Notifications listener = Notifications.sInstance;
            String title = listener == null ? null : listener.playing();
            mNowPlaying.setText(title == null ? getString(R.string.nothing_playing) : title);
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

    private void timerSettings(SharedPreferences prefs) {
        int total = Settings.duration(prefs);
        LinearLayout row = new LinearLayout(this);
        NumberPicker[] wheels = new NumberPicker[3];
        int[] labels = {R.string.hours, R.string.minutes, R.string.secs};
        int[] values = {total / 3600, total / 60 % 60, total % 60};
        for (int i = 0; i < 3; i++) {
            LinearLayout column = column();
            column.setGravity(Gravity.CENTER_HORIZONTAL);
            TextView label = new TextView(this);
            label.setText(labels[i]);
            column.addView(label);
            wheels[i] = new NumberPicker(this);
            wheels[i].setMinValue(0);
            wheels[i].setMaxValue(i == 0 ? 23 : 59);
            wheels[i].setValue(values[i]);
            wheels[i].setOnValueChangedListener((v, old, value) -> {
                int seconds = wheels[0].getValue() * 3600 + wheels[1].getValue() * 60
                        + wheels[2].getValue();
                // A zero timer would ring at once.
                prefs.edit().putInt(Settings.DURATION, Math.max(1, seconds)).apply();
            });
            column.addView(wheels[i]);
            row.addView(column, new LinearLayout.LayoutParams(0,
                    LinearLayout.LayoutParams.WRAP_CONTENT, 1));
        }
        mList.addView(row);
        button(R.string.timer_toggle, v -> timer(false));
        button(R.string.stop_alarm, v -> timer(true));
        text(R.string.trigger);
        spinner(R.array.triggers, Settings.TRIGGER, Settings.TRIGGER_LONG);
        toggle(R.string.vibrate, Settings.VIBRATE, true);
        toggle(R.string.keep_on, Settings.KEEP_ON, false);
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
        PackageManager pm = getPackageManager();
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
        SharedPreferences prefs = Settings.prefs(this);
        Set<String> chosen = new HashSet<>(prefs.getStringSet(Settings.APPS, new HashSet<>()));
        boolean[] checked = new boolean[names.length];
        for (int i = 0; i < names.length; i++) checked[i] = chosen.contains(names[i]);
        new AlertDialog.Builder(this)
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
                    build();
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

    private void playerButton(LinearLayout row, int label, int step) {
        Button button = new Button(this);
        button.setText(label);
        button.setOnClickListener(v -> {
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
        });
        row.addView(button, new LinearLayout.LayoutParams(0,
                LinearLayout.LayoutParams.WRAP_CONTENT, 1));
    }

    private void weather() {
        String name = Weather.city(this);
        TextView current = text(R.string.weather_off);
        if (!name.isEmpty()) current.setText(getString(R.string.weather_on, name));
        EditText city = new EditText(this);
        city.setSingleLine(true);
        city.setHint(R.string.city);
        city.setText(name);
        mList.addView(city);
        button(R.string.save_city, v -> {
            String typed = city.getText().toString().trim();
            if (typed.isEmpty()) return;
            new AlertDialog.Builder(this)
                    .setMessage(getString(R.string.consent, typed))
                    .setNegativeButton(android.R.string.cancel, null)
                    .setPositiveButton(android.R.string.ok, (dialog, which) -> new Thread(() -> {
                        String found = Weather.choose(getApplicationContext(), typed);
                        runOnUiThread(() -> {
                            if (found == null) {
                                toast(R.string.city_failed);
                                return;
                            }
                            Settings.prefs(this).edit()
                                    .putBoolean(Settings.WEATHER, true).apply();
                            if (!isDestroyed()) build();
                            redraw();
                        });
                    }).start())
                    .show();
        });
        button(R.string.forget_city, v -> {
            Weather.forget(this);
            build();
            redraw();
        });
    }

    private void redraw() {
        if (CardService.sInstance != null) CardService.sInstance.redraw();
    }

    private void toast(int id) {
        Toast.makeText(this, id, Toast.LENGTH_SHORT).show();
    }

    private LinearLayout column() {
        LinearLayout view = new LinearLayout(this);
        view.setOrientation(LinearLayout.VERTICAL);
        return view;
    }

    private void header(int id) {
        TextView view = text(id);
        view.setTextSize(20);
    }

    private TextView text(int id) {
        TextView view = new TextView(this);
        view.setText(id);
        view.setPadding(16, 8, 16, 8);
        mList.addView(view);
        return view;
    }

    private void button(int label, View.OnClickListener listener) {
        Button view = new Button(this);
        view.setText(label);
        view.setOnClickListener(listener);
        mList.addView(view);
    }

    private void toggle(int label, String key, boolean fallback) {
        SharedPreferences prefs = Settings.prefs(this);
        Switch view = new Switch(this);
        view.setText(label);
        view.setPadding(16, 12, 16, 12);
        view.setChecked(prefs.getBoolean(key, fallback));
        view.setOnCheckedChangeListener((v, on) -> {
            prefs.edit().putBoolean(key, on).apply();
            redraw();
        });
        mList.addView(view);
    }

    /** A drop-down whose position is the stored value. */
    private void spinner(int items, String key, int fallback) {
        SharedPreferences prefs = Settings.prefs(this);
        Spinner view = new Spinner(this);
        ArrayAdapter<CharSequence> adapter = ArrayAdapter.createFromResource(this, items,
                android.R.layout.simple_spinner_item);
        adapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);
        view.setAdapter(adapter);
        view.setSelection(Math.min(prefs.getInt(key, fallback), adapter.getCount() - 1));
        view.setOnItemSelectedListener(new AdapterView.OnItemSelectedListener() {
            @Override public void onItemSelected(AdapterView<?> parent, View v, int position,
                    long id) {
                if (position == prefs.getInt(key, fallback)) return;
                prefs.edit().putInt(key, position).apply();
                redraw();
            }

            @Override public void onNothingSelected(AdapterView<?> parent) {}
        });
        mList.addView(view);
    }

    private void number(int label, String key, int fallback, int min, int max) {
        SharedPreferences prefs = Settings.prefs(this);
        text(label);
        NumberPicker picker = new NumberPicker(this);
        picker.setMinValue(min);
        picker.setMaxValue(max);
        picker.setValue(prefs.getInt(key, fallback));
        picker.setOnValueChangedListener((v, old, value) ->
                prefs.edit().putInt(key, value).apply());
        mList.addView(picker);
    }
}
