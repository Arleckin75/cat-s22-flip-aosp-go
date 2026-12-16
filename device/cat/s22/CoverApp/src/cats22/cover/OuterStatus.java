/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cover;

import android.Manifest;
import android.app.AlarmManager;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.location.LocationManager;
import android.media.AudioDeviceInfo;
import android.media.AudioDeviceCallback;
import android.media.AudioManager;
import android.net.wifi.WifiManager;
import android.os.Handler;
import android.telephony.AccessNetworkConstants;
import android.telephony.SubscriptionManager;
import android.telephony.TelephonyManager;
import android.telephony.ims.ImsMmTelManager;
import android.telephony.ims.ImsStateCallback;
import android.telephony.ims.RegistrationManager;
import android.util.Log;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.function.Consumer;

/** Event-driven status sources; no timer, and no display wake for ordinary status. */
final class OuterStatus {
    static final String ACTION_VOLUME_KEY = "cats22.cover.action.VOLUME_KEY";
    private final Context mContext;
    private final Handler mHandler;
    private final Consumer<Map<String, String>> mPublish;
    private final Map<String, String> mValues = new LinkedHashMap<>();
    private ImsMmTelManager mIms;
    private RegistrationManager.RegistrationCallback mImsCallback;
    private ImsStateCallback mImsStateCallback;
    private boolean mRegistrationActive;
    private int mSubId = Integer.MIN_VALUE;

    OuterStatus(Context context, Handler handler, Consumer<Map<String, String>> publish) {
        mContext = context;
        mHandler = handler;
        mPublish = publish;
    }

    void start() {
        // A key at a volume boundary causes no VOLUME_CHANGED broadcast.
        // Only the trusted framework may request this post-key readback.
        mContext.registerReceiver(new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                int stream = intent.getIntExtra("stream", -1);
                if (stream != AudioManager.STREAM_MUSIC
                        && stream != AudioManager.STREAM_VOICE_CALL) return;
                updateVolume(mContext.getSystemService(AudioManager.class), stream);
                refresh();
            }
        }, new IntentFilter(ACTION_VOLUME_KEY), Manifest.permission.STATUS_BAR_SERVICE,
                mHandler, Context.RECEIVER_EXPORTED);
        try {
            mContext.getSystemService(SubscriptionManager.class).addOnSubscriptionsChangedListener(
                    mHandler::post, new SubscriptionManager.OnSubscriptionsChangedListener() {
                        @Override public void onSubscriptionsChanged() { refresh(); }
                    });
        } catch (SecurityException e) {
            Log.w("CatS22Cover", "cover subscriptions", e);
        }
        mContext.getSystemService(AudioManager.class).registerAudioDeviceCallback(new AudioDeviceCallback() {
            @Override public void onAudioDevicesAdded(AudioDeviceInfo[] devices) { refresh(); }
            @Override public void onAudioDevicesRemoved(AudioDeviceInfo[] devices) { refresh(); }
        }, mHandler);
        IntentFilter filter = new IntentFilter();
        filter.addAction(AlarmManager.ACTION_NEXT_ALARM_CLOCK_CHANGED);
        filter.addAction(AudioManager.RINGER_MODE_CHANGED_ACTION);
        filter.addAction(AudioManager.VOLUME_CHANGED_ACTION);
        filter.addAction(AudioManager.ACTION_HEADSET_PLUG);
        filter.addAction(BluetoothAdapter.ACTION_STATE_CHANGED);
        filter.addAction(BluetoothAdapter.ACTION_CONNECTION_STATE_CHANGED);
        filter.addAction(LocationManager.MODE_CHANGED_ACTION);
        filter.addAction(LocationManager.HIGH_POWER_REQUEST_CHANGE_ACTION);
        filter.addAction(WifiManager.WIFI_AP_STATE_CHANGED_ACTION);
        filter.addAction(SubscriptionManager.ACTION_DEFAULT_SUBSCRIPTION_CHANGED);
        filter.addAction(Intent.ACTION_USER_UNLOCKED);
        mContext.registerReceiver(new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                if (AudioManager.VOLUME_CHANGED_ACTION.equals(intent.getAction())) {
                    int stream = intent.getIntExtra(AudioManager.EXTRA_VOLUME_STREAM_TYPE_ALIAS,
                            intent.getIntExtra(AudioManager.EXTRA_VOLUME_STREAM_TYPE, -1));
                    AudioManager audio = mContext.getSystemService(AudioManager.class);
                    int relevant = audio.getMode() == AudioManager.MODE_NORMAL
                            ? AudioManager.STREAM_MUSIC : AudioManager.STREAM_VOICE_CALL;
                    if (stream == relevant || stream == AudioManager.STREAM_RING) {
                        updateVolume(audio, stream);
                    }
                }
                refresh();
            }
        }, filter, null, mHandler, Context.RECEIVER_EXPORTED);
        CoverNotifications.setObserver(() -> mHandler.post(this::refresh));
        refresh();
    }

    private void updateVolume(AudioManager audio, int stream) {
        int value = audio.getStreamVolume(stream);
        int maximum = audio.getStreamMaxVolume(stream);
        mValues.put("volume", Integer.toString(value));
        mValues.put("volume_max", Integer.toString(maximum));
        mValues.put("volume_seq", Long.toString(android.os.SystemClock.elapsedRealtimeNanos()));
        Log.i("CatS22Cover", "volume stream=" + stream + " value=" + value + "/" + maximum);
    }

    private void refresh() {
        AudioManager audio = mContext.getSystemService(AudioManager.class);
        mValues.put("ringer", Integer.toString(audio.getRingerMode()));
        boolean wired = false;
        for (AudioDeviceInfo device : audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS)) {
            int type = device.getType();
            wired |= type == AudioDeviceInfo.TYPE_WIRED_HEADSET
                    || type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES
                    || type == AudioDeviceInfo.TYPE_USB_HEADSET;
        }
        mValues.put("headset", wired ? "1" : "0");
        BluetoothAdapter adapter = mContext.getSystemService(BluetoothManager.class).getAdapter();
        try {
            mValues.put("bluetooth", adapter == null || !adapter.isEnabled() ? "0"
                    : adapter.getConnectionState() == BluetoothAdapter.STATE_CONNECTED ? "2" : "1");
        } catch (SecurityException e) {
            mValues.put("bluetooth", "0");
        }
        mValues.put("hotspot", mContext.getSystemService(WifiManager.class).isWifiApEnabled()
                ? "1" : "0");
        // This is the location setting, not a claim that GPS currently has a fix.
        mValues.put("location", mContext.getSystemService(LocationManager.class).isLocationEnabled()
                ? "1" : "0");
        mValues.put("alarm_set", mContext.getSystemService(AlarmManager.class)
                .getNextAlarmClock() != null ? "1" : "0");
        mValues.put("alarm_firing", CoverNotifications.isAlarmFiring() ? "1" : "0");
        updateImsSubscription();
        mPublish.accept(new LinkedHashMap<>(mValues));
    }

    private void updateImsSubscription() {
        int subId = SubscriptionManager.getDefaultVoiceSubscriptionId();
        if (subId == mSubId) return;
        if (mIms != null && mImsCallback != null) {
            try { mIms.unregisterImsRegistrationCallback(mImsCallback); }
            catch (RuntimeException e) { Log.w("CatS22Cover", "unregister IMS", e); }
        }
        if (mIms != null && mImsStateCallback != null) {
            try { mIms.unregisterImsStateCallback(mImsStateCallback); }
            catch (RuntimeException e) { Log.w("CatS22Cover", "unregister IMS state", e); }
        }
        mRegistrationActive = false;
        mSubId = subId;
        mIms = null;
        mValues.put("vowifi", "0");
        if (!SubscriptionManager.isValidSubscriptionId(subId)) return;
        try {
            mIms = ImsMmTelManager.createForSubscriptionId(subId);
            final int registrationSub = subId;
            mImsCallback = new RegistrationManager.RegistrationCallback() {
                @Override public void onRegistered(int transport) {
                    if (mImsCallback != this || mSubId != registrationSub || !mRegistrationActive) return;
                    mValues.put("vowifi", transport == AccessNetworkConstants.TRANSPORT_TYPE_WLAN
                            ? "1" : "0");
                    mPublish.accept(new LinkedHashMap<>(mValues));
                }
                @Override public void onUnregistered(android.telephony.ims.ImsReasonInfo reason) {
                    if (mImsCallback != this || mSubId != registrationSub) return;
                    mValues.put("vowifi", "0");
                    mPublish.accept(new LinkedHashMap<>(mValues));
                }
            };
            mImsStateCallback = new ImsStateCallback() {
                @Override public void onAvailable() {
                    if (mImsStateCallback != this || mSubId != registrationSub || mRegistrationActive) return;
                    try {
                        mIms.registerImsRegistrationCallback(mHandler::post, mImsCallback);
                        mRegistrationActive = true;
                    } catch (Exception e) {
                        Log.i("CatS22Cover", "IMS registration callback: " + e.getMessage());
                    }
                }
                @Override public void onUnavailable(int reason) {
                    if (mImsStateCallback != this || mSubId != registrationSub) return;
                    mRegistrationActive = false;
                    try { mIms.unregisterImsRegistrationCallback(mImsCallback); }
                    catch (RuntimeException ignored) { }
                    mValues.put("vowifi", "0");
                    mPublish.accept(new LinkedHashMap<>(mValues));
                }
                @Override public void onError() {
                    if (mImsStateCallback != this) return;
                    onUnavailable(0);
                    mSubId = Integer.MIN_VALUE; // retry on the next real status event
                }
            };
            // IMS may start much later than the companion. Subscribe to its
            // availability instead of retrying on a timer or staying on no IMS.
            mIms.registerImsStateCallback(mHandler::post, mImsStateCallback);
        } catch (Exception e) {
            Log.i("CatS22Cover", "IMS registration unavailable: " + e.getMessage());
        }
    }
}
