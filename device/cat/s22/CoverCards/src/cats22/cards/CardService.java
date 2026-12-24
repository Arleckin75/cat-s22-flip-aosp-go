/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cards;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.graphics.Bitmap;
import android.media.AudioAttributes;
import android.media.Ringtone;
import android.media.RingtoneManager;
import android.os.BatteryManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.os.Message;
import android.os.Messenger;
import android.os.PowerManager;
import android.os.RemoteException;
import android.os.SystemClock;
import android.telephony.SignalStrength;
import android.telephony.TelephonyManager;
import android.text.format.DateUtils;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.widget.Toast;

import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;

/**
 * Chooses the card and sends it to the system cover app while the lid is
 * closed. See CardHost in CatS22Cover for the protocol.
 */
public class CardService extends Service {
    private static final int MSG_HELLO = 1, MSG_LID = 2, MSG_KEY = 3;
    private static final int MSG_CARD = 10, MSG_CLEAR = 11;
    /** The cover stays lit for at most a minute, so stop drawing after that. */
    private static final long ACTIVE_MS = 60_000;
    private static final long ALARM_MS = 30_000;
    static final String ACTION_ALARM = "cats22.cards.action.ALARM";
    static final String ACTION_STOP = "cats22.cards.action.STOP";
    private static final long DOUBLE_MS = 700;
    private static final int NOTICE_ID = 1;

    static CardService sInstance;

    private final Handler mHandler = new Handler(Looper.getMainLooper());
    private final Renderer mRenderer = new Renderer();
    private final Messenger mIncoming = new Messenger(new Handler(Looper.getMainLooper()) {
        @Override
        public void handleMessage(Message msg) {
            onMessage(msg);
        }
    });
    private final Runnable mTick = this::tick;
    private final Runnable mStopAlarm = this::stopAlarm;
    private Messenger mHost;
    private boolean mLidClosed;
    private long mActiveUntil, mCardSince, mLastPress;
    private int mIndex, mShown, mScroll;
    private String mCard;
    private Ringtone mRingtone;
    private PowerManager.WakeLock mAlarmLock;

    @Override public void onCreate() {
        super.onCreate();
        sInstance = this;
        // Alarms do not survive a reboot: set the running timer again.
        long end = Settings.prefs(this).getLong(Settings.TIMER_END, 0);
        if (end > System.currentTimeMillis()) schedule(end);
    }

    /** Only TimerReceiver starts the service; the system cover app binds it. */
    @Override public int onStartCommand(Intent intent, int flags, int startId) {
        if (intent != null && ACTION_ALARM.equals(intent.getAction())) onAlarm();
        return START_NOT_STICKY;
    }

    private void schedule(long end) {
        getSystemService(AlarmManager.class).setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP, end, alarmIntent());
    }

    @Override public void onDestroy() {
        stopAlarm();
        mHandler.removeCallbacks(mTick);
        sInstance = null;
        super.onDestroy();
    }

    @Override public IBinder onBind(Intent intent) {
        return mIncoming.getBinder();
    }

    private void onMessage(Message msg) {
        if (msg.what == MSG_HELLO) {
            mHost = msg.replyTo;
        } else if (msg.what == MSG_LID) {
            mLidClosed = msg.arg1 == 0;
            if (mLidClosed) {
                restart();
            } else {
                mHandler.removeCallbacks(mTick);
                clear();
            }
        } else if (msg.what == MSG_KEY) {
            onKey(msg.arg1 == 1);
        }
    }

    /**
     * Any press stops a ringing alarm. The chosen trigger (long press, or a
     * second short press soon after the first) starts or cancels the timer;
     * a single short press shows the next card.
     */
    private void onKey(boolean longPress) {
        if (mRingtone != null) {
            stopAlarm();
            return;
        }
        int trigger = Settings.prefs(this).getInt(Settings.TRIGGER, Settings.TRIGGER_LONG);
        long now = SystemClock.uptimeMillis();
        boolean second = !longPress && now - mLastPress < DOUBLE_MS;
        mLastPress = longPress || second ? 0 : now;
        if (longPress && trigger == Settings.TRIGGER_LONG
                || second && trigger == Settings.TRIGGER_DOUBLE) {
            toggleTimer();
        } else if (!longPress && mLidClosed) {
            mIndex++;
            mShown = 0;
            mCardSince = now;
            mScroll = 0;
            mActiveUntil = now + ACTIVE_MS;
            mHandler.removeCallbacks(mTick);
            mHandler.post(mTick);
        }
    }

    void toggleTimer() {
        SharedPreferences prefs = Settings.prefs(this);
        if (prefs.getLong(Settings.TIMER_END, 0) > System.currentTimeMillis()) {
            getSystemService(AlarmManager.class).cancel(alarmIntent());
            prefs.edit().putLong(Settings.TIMER_END, 0).apply();
            Toast.makeText(this, R.string.timer_cancelled, Toast.LENGTH_SHORT).show();
        } else {
            int seconds = Settings.duration(prefs);
            long end = System.currentTimeMillis() + seconds * 1000L;
            prefs.edit().putLong(Settings.TIMER_END, end).apply();
            schedule(end);
            Toast.makeText(this, getString(R.string.timer_started,
                            DateUtils.formatElapsedTime(seconds)),
                    Toast.LENGTH_SHORT).show();
        }
        restart();
    }

    /** A notification with a stop button, for when the phone is open. */
    private void showAlarmNotice(boolean show) {
        NotificationManager manager = getSystemService(NotificationManager.class);
        if (!show) {
            manager.cancel(NOTICE_ID);
            return;
        }
        manager.createNotificationChannel(new NotificationChannel("timer",
                getString(R.string.timer), NotificationManager.IMPORTANCE_HIGH));
        PendingIntent stop = PendingIntent.getBroadcast(this, 1,
                new Intent(this, TimerReceiver.class).setAction(ACTION_STOP),
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        manager.notify(NOTICE_ID, new Notification.Builder(this, "timer")
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle(getString(R.string.timer_done))
                .setOngoing(true)
                .addAction(new Notification.Action.Builder(null,
                        getString(R.string.stop_alarm), stop).build())
                .build());
    }

    private PendingIntent alarmIntent() {
        return PendingIntent.getBroadcast(this, 0, new Intent(this, TimerReceiver.class),
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
    }

    private void onAlarm() {
        Settings.prefs(this).edit().putLong(Settings.TIMER_END, 0).apply();
        stopAlarm();
        mAlarmLock = getSystemService(PowerManager.class)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "cats22.cards:timer");
        mAlarmLock.acquire(ALARM_MS + 2000);
        mRingtone = RingtoneManager.getRingtone(this,
                RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM));
        if (mRingtone != null) {
            mRingtone.setAudioAttributes(new AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM).build());
            mRingtone.setLooping(true);
            mRingtone.play();
        }
        if (Settings.prefs(this).getBoolean(Settings.VIBRATE, true)) {
            getSystemService(Vibrator.class).vibrate(
                    VibrationEffect.createWaveform(new long[] {0, 500, 500}, 0));
        }
        showAlarmNotice(true);
        mHandler.postDelayed(mStopAlarm, ALARM_MS);
        restart();
    }

    void stopAlarm() {
        mHandler.removeCallbacks(mStopAlarm);
        if (mRingtone == null) return;
        mRingtone.stop();
        mRingtone = null;
        getSystemService(Vibrator.class).cancel();
        showAlarmNotice(false);
        if (mAlarmLock != null && mAlarmLock.isHeld()) mAlarmLock.release();
        clear();
        stopSelf();  // stays while the cover app is bound
    }

    void onNotifications(boolean fresh) {
        if (!mLidClosed) return;
        SharedPreferences prefs = Settings.prefs(this);
        boolean wake = fresh && Settings.enabled(prefs, Settings.NOTIFICATIONS)
                && prefs.getBoolean(Settings.WAKE, true);
        if (fresh) {
            restart();
            // Start the round at the new notification.
            if (wake) mIndex = Math.max(0, cards().indexOf(Settings.NOTIFICATIONS));
        } else {
            redraw();
        }
    }

    /** Something on a card changed: draw again without restarting the round. */
    void redraw() {
        if (!mLidClosed) return;
        mHandler.removeCallbacks(mTick);
        mHandler.post(mTick);
    }

    private void restart() {
        mActiveUntil = SystemClock.uptimeMillis() + ACTIVE_MS;
        mCardSince = SystemClock.uptimeMillis();
        mIndex = 0;
        mShown = 0;
        mScroll = 0;
        mHandler.removeCallbacks(mTick);
        mHandler.post(mTick);
    }

    /** The cards that have something to show now, in the chosen order. */
    List<String> cards() {
        SharedPreferences prefs = Settings.prefs(this);
        Notifications listener = Notifications.sInstance;
        List<String> cards = new ArrayList<>();
        for (String card : Settings.order(prefs)) {
            if (!Settings.enabled(prefs, card)) continue;
            switch (card) {
                case Settings.TIMER:
                    if (prefs.getLong(Settings.TIMER_END, 0) <= System.currentTimeMillis()) {
                        continue;
                    }
                    break;
                case Settings.NOTIFICATIONS:
                    if (listener == null || listener.count() == 0) continue;
                    break;
                case Settings.MUSIC:
                    if (listener == null || listener.playing() == null) continue;
                    break;
                case Settings.WEATHER:
                    Weather.refresh(this, () -> mHandler.post(this::redraw));
                    if (Weather.mark(this) < 0) continue;
                    break;
                default:
                    break;
            }
            cards.add(card);
        }
        return cards;
    }

    private void tick() {
        long now = SystemClock.uptimeMillis();
        boolean ringing = mRingtone != null;
        SharedPreferences prefs = Settings.prefs(this);
        int mode = prefs.getInt(Settings.MODE, Settings.MODE_ONCE);
        boolean keepTimer = prefs.getBoolean(Settings.KEEP_ON, false)
                && prefs.getLong(Settings.TIMER_END, 0) > System.currentTimeMillis();
        // The alarm shows with the lid open or closed; the lid state may be unknown.
        if (ringing) {
            send(mRenderer.timer(0, true), 3000, true);
            mHandler.postDelayed(mTick, 1000);
            return;
        }
        if (!mLidClosed) return;
        long each = prefs.getInt(Settings.SECONDS, 4) * 1000L;
        if (now - mCardSince >= each) {
            mIndex++;
            mShown++;
            mCardSince = now;
            mScroll = 0;
        }
        List<String> cards = cards();
        boolean done = mode == Settings.MODE_ONCE && mShown >= cards.size();
        if (cards.isEmpty() || done && !keepTimer) {
            // Nothing of ours: the service shows its own clock and status.
            clear();
            // Keep looking while the lid is closed: a song may start later.
            // Its round has not begun yet, so nothing counts as shown.
            if (cards.isEmpty()) {
                mShown = 0;
                mCardSince = now;
                if (mode == Settings.MODE_CONTINUOUS || now <= mActiveUntil) {
                    mHandler.postDelayed(mTick, 2000);
                }
            }
            return;
        }
        String card = done ? Settings.TIMER : cards.get(mIndex % cards.size());
        if (!card.equals(mCard)) mScroll = 0;
        mCard = card;
        long delay = Math.max(250, each - (now - mCardSince));
        if (card.equals(Settings.TIMER)) delay = Math.min(delay, 1000);
        if (card.equals(Settings.MUSIC)) delay = 250;
        if (card.equals(Settings.NOTIFICATIONS)) delay = Math.min(delay, 2000);
        // The cards themselves keep the cover lit: for one round, or for good.
        send(picture(card, mScroll), (int) delay + 2000, true);
        if (card.equals(Settings.MUSIC)) mScroll += 2;
        mHandler.postDelayed(mTick, delay);
    }

    /** The picture of one card as it is now; also used by the settings preview. */
    Bitmap picture(String card, int scroll) {
        return picture(this, mRenderer, card, scroll);
    }

    static Bitmap picture(Context context, Renderer renderer, String card, int scroll) {
        SharedPreferences prefs = Settings.prefs(context);
        Notifications listener = Notifications.sInstance;
        switch (card) {
            case Settings.TIMER:
                long left = prefs.getLong(Settings.TIMER_END, 0) - System.currentTimeMillis();
                return renderer.timer(left > 0 ? (left + 999) / 1000
                        : Settings.duration(prefs), false);
            case Settings.MUSIC:
                String title = listener == null ? null : listener.playing();
                return renderer.music(title == null || title.isEmpty()
                        ? context.getString(R.string.now_playing) : title, scroll);
            case Settings.CLOCK:
                Calendar time = Calendar.getInstance();
                return renderer.clock(time.get(Calendar.HOUR_OF_DAY),
                        time.get(Calendar.MINUTE), prefs.getBoolean(Settings.HOURS24, true),
                        prefs.getBoolean(Settings.BATTERY, true) ? battery(context) : -1,
                        prefs.getBoolean(Settings.SIGNAL, false) ? signal(context) : -1,
                        prefs.getBoolean(Settings.DATE, false) ? DateUtils.formatDateTime(context,
                                time.getTimeInMillis(), DateUtils.FORMAT_SHOW_DATE
                                        | DateUtils.FORMAT_NO_YEAR
                                        | DateUtils.FORMAT_NUMERIC_DATE) : null);
            case Settings.WEATHER:
                return renderer.weather(Math.max(0, Weather.mark(context)));
            case Settings.EMOTION:
                return renderer.face(prefs.getInt(Settings.FACE, 1));
            default:
                if (listener == null) return renderer.notifications(null, 0, 0, 0);
                Notifications.Summary summary = listener.summary();
                // Apps take turns, two seconds each.
                int apps = summary.icons.size();
                int index = apps == 0 ? 0
                        : (int) (SystemClock.uptimeMillis() / 2000 % apps);
                return renderer.notifications(apps == 0 ? null : summary.icons.get(index),
                        summary.count, index, apps);
        }
    }

    private static int battery(Context context) {
        Intent status = context.getApplicationContext().registerReceiver(null,
                new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
        if (status == null) return -1;
        int level = status.getIntExtra(BatteryManager.EXTRA_LEVEL, -1);
        int scale = status.getIntExtra(BatteryManager.EXTRA_SCALE, 0);
        return level < 0 || scale <= 0 ? -1 : level * 100 / scale;
    }

    private static int signal(Context context) {
        SignalStrength strength =
                context.getSystemService(TelephonyManager.class).getSignalStrength();
        return strength == null ? 0 : strength.getLevel();
    }

    private void send(Bitmap picture, int ttl, boolean wake) {
        Bundle data = new Bundle();
        data.putByteArray("rgb565", Renderer.rgb565(picture));
        data.putInt("ttl_ms", ttl);
        data.putBoolean("wake", wake);
        Message msg = Message.obtain(null, MSG_CARD);
        msg.setData(data);
        deliver(msg);
    }

    private void clear() {
        deliver(Message.obtain(null, MSG_CLEAR));
    }

    private void deliver(Message msg) {
        if (mHost == null) return;
        try {
            mHost.send(msg);
        } catch (RemoteException e) {
            mHost = null;
        }
    }
}
