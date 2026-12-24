/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cover;

import android.app.AlertDialog;
import android.content.BroadcastReceiver;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.ServiceConnection;
import android.content.SharedPreferences;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.os.Bundle;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.os.Message;
import android.os.Messenger;
import android.os.RemoteException;
import android.preference.ListPreference;
import android.util.Log;

import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.List;

/**
 * Lets one installed app draw cover cards. The user picks it in the settings,
 * which pins its signing certificate; this persistent process then binds to
 * the app's service (action CARD_CLIENT, guarded by BIND_CARD) and passes its
 * pictures on to cat_s22_cover. The app gets the lid and programmable key.
 *
 * Messenger protocol, host to app: MSG_HELLO (replyTo), MSG_LID (arg1 1 open,
 * 0 closed), MSG_KEY (arg1 1 long press). App to host: MSG_CARD (data:
 * "rgb565" 32768 bytes high byte first, "ttl_ms", "wake") and MSG_CLEAR.
 */
final class CardHost {
    private static final String TAG = "CatS22Cover";
    private static final String ACTION = "cats22.cover.action.CARD_CLIENT";
    private static final String PERMISSION = "cats22.cover.permission.BIND_CARD";
    private static final String KEY_APP = "card_app";
    private static final String KEY_CERT = "card_cert";
    private static final String KEY_DEFAULT_DONE = "card_bundled_disabled";
    private static final String BUNDLED = "cats22.cards";
    private static final int MSG_HELLO = 1, MSG_LID = 2, MSG_KEY = 3;
    private static final int MSG_CARD = 10, MSG_CLEAR = 11;
    private static final int BYTES = 128 * 128 * 2;

    private final Context mContext;
    private final Handler mHandler = new Handler(Looper.getMainLooper());
    private final Messenger mIncoming = new Messenger(new Handler(Looper.getMainLooper()) {
        @Override
        public void handleMessage(Message msg) {
            onMessage(msg);
        }
    });
    private ServiceConnection mConnection;
    private Messenger mRemote;
    private int mUid = -1;
    private boolean mLidOpen = true;  // until the first hall event
    // Held so the listener is not garbage collected.
    private SharedPreferences.OnSharedPreferenceChangeListener mPrefsListener;

    CardHost(Context context) {
        mContext = context;
    }

    void start() {
        mPrefsListener = (prefs, key) -> {
            if (KEY_APP.equals(key) || KEY_CERT.equals(key)) bind();
        };
        Config.prefs(mContext).registerOnSharedPreferenceChangeListener(mPrefsListener);
        BroadcastReceiver receiver = new BroadcastReceiver() {
            @Override
            public void onReceive(Context context, Intent intent) {
                // Other apps' installs must not restart the card app.
                if (intent.getData() != null && !intent.getData().getSchemeSpecificPart()
                        .equals(selectedPackage())) return;
                bind();
            }
        };
        mContext.registerReceiver(receiver, new IntentFilter(Intent.ACTION_USER_UNLOCKED));
        IntentFilter packages = new IntentFilter(Intent.ACTION_PACKAGE_ADDED);
        packages.addAction(Intent.ACTION_PACKAGE_REMOVED);
        packages.addAction(Intent.ACTION_PACKAGE_CHANGED);  // enabled or disabled
        packages.addDataScheme("package");
        mContext.registerReceiver(receiver, packages);
        bind();
    }

    /**
     * The preinstalled card app is off until the user turns it on, in
     * Settings > Apps or on our settings page. "Disabled by the user" rather
     * than disabled in its manifest, so that Settings lists it and can enable
     * it. Done once: the user's later choice is kept.
     */
    static void disableBundledOnce(Context context) {
        SharedPreferences prefs = Config.prefs(context);
        if (prefs.getBoolean(KEY_DEFAULT_DONE, false)) return;
        try {
            context.getPackageManager().setApplicationEnabledSetting(BUNDLED,
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED_USER, 0);
        } catch (IllegalArgumentException | SecurityException e) {
            Log.w(TAG, "cannot disable " + BUNDLED, e);
            return;
        }
        prefs.edit().putBoolean(KEY_DEFAULT_DONE, true).apply();
    }

    void lid(boolean open) {
        mHandler.post(() -> {
            mLidOpen = open;
            send(MSG_LID, open ? 1 : 0);
        });
    }

    void key(boolean longPress) {
        send(MSG_KEY, longPress ? 1 : 0);
    }

    private String selectedPackage() {
        ComponentName name = ComponentName.unflattenFromString(
                Config.prefs(mContext).getString(KEY_APP, ""));
        return name == null ? "" : name.getPackageName();
    }

    private void unbind() {
        if (mConnection != null) mContext.unbindService(mConnection);
        mConnection = null;
        mRemote = null;
        mUid = -1;
        CoverLink.card("");
    }

    private void bind() {
        unbind();
        SharedPreferences prefs = Config.prefs(mContext);
        ComponentName name = ComponentName.unflattenFromString(prefs.getString(KEY_APP, ""));
        if (name == null) return;
        PackageManager pm = mContext.getPackageManager();
        try {
            if (!PERMISSION.equals(pm.getServiceInfo(name, 0).permission)
                    || !pm.hasSigningCertificate(name.getPackageName(),
                            bytes(prefs.getString(KEY_CERT, "")),
                            PackageManager.CERT_INPUT_SHA256)) {
                Log.w(TAG, "card app rejected: " + name);
                return;
            }
            mUid = pm.getPackageUid(name.getPackageName(), 0);
        } catch (PackageManager.NameNotFoundException | IllegalArgumentException e) {
            return;  // not installed, or not available before the first unlock
        }
        ServiceConnection connection = new ServiceConnection() {
            @Override
            public void onServiceConnected(ComponentName component, IBinder binder) {
                if (mConnection != this) return;
                mRemote = new Messenger(binder);
                send(MSG_HELLO, 0);
                send(MSG_LID, mLidOpen ? 1 : 0);
            }

            @Override
            public void onServiceDisconnected(ComponentName component) {
                if (mConnection != this) return;
                mRemote = null;
                CoverLink.card("");
            }

            @Override
            public void onBindingDied(ComponentName component) {
                if (mConnection == this) bind();
            }
        };
        try {
            if (mContext.bindService(new Intent(ACTION).setComponent(name), connection,
                    Context.BIND_AUTO_CREATE)) {
                mConnection = connection;
            } else {
                mContext.unbindService(connection);
            }
        } catch (SecurityException e) {
            Log.w(TAG, "card app " + name, e);
        }
    }

    private void send(int what, int arg) {
        if (mRemote == null) return;
        Message msg = Message.obtain(null, what, arg, 0);
        msg.replyTo = mIncoming;
        try {
            mRemote.send(msg);
        } catch (RemoteException e) {
            Log.w(TAG, "card app gone", e);
        }
    }

    private void onMessage(Message msg) {
        if (mUid < 0 || msg.sendingUid != mUid) return;
        if (msg.what == MSG_CLEAR) {
            CoverLink.card("");
        } else if (msg.what == MSG_CARD) {
            Bundle data = msg.getData();
            byte[] pixels = data.getByteArray("rgb565");
            if (pixels == null || pixels.length != BYTES) return;
            StringBuilder out = new StringBuilder(BYTES * 2 + 16);
            out.append(Math.max(0, data.getInt("ttl_ms"))).append(' ')
                    .append(data.getBoolean("wake") ? 1 : 0).append('\n').append(hex(pixels));
            CoverLink.card(out.toString());
        }
    }

    /** Fills the settings list with the apps that offer cards. */
    static void attach(ListPreference list) {
        Context context = list.getContext();
        PackageManager pm = context.getPackageManager();
        List<CharSequence> labels = new ArrayList<>();
        List<CharSequence> values = new ArrayList<>();
        labels.add(context.getString(R.string.pref_card_none));
        values.add("");
        for (ResolveInfo info : pm.queryIntentServices(new Intent(ACTION),
                PackageManager.MATCH_DISABLED_COMPONENTS)) {
            if (!PERMISSION.equals(info.serviceInfo.permission)) continue;
            labels.add(info.loadLabel(pm));
            values.add(new ComponentName(info.serviceInfo.packageName, info.serviceInfo.name)
                    .flattenToString());
        }
        list.setEntries(labels.toArray(new CharSequence[0]));
        list.setEntryValues(values.toArray(new CharSequence[0]));
        String current = Config.prefs(context).getString(KEY_APP, "");
        list.setValue(values.contains(current) ? current : "");
        list.setOnPreferenceChangeListener((preference, value) -> {
            ComponentName name = ComponentName.unflattenFromString((String) value);
            if (name != null && disabled(pm, name.getPackageName())) {
                askToEnable(list, name, (String) value);
                return false;
            }
            pin(context, name);
            return true;
        });
    }

    /** Pin the certificate before the new value is saved. */
    private static void pin(Context context, ComponentName name) {
        String cert = name == null ? ""
                : certificate(context.getPackageManager(), name.getPackageName());
        Config.prefs(context).edit().putString(KEY_CERT, cert).apply();
    }

    private static boolean disabled(PackageManager pm, String packageName) {
        try {
            return !pm.getApplicationInfo(packageName, 0).enabled;
        } catch (PackageManager.NameNotFoundException e) {
            return false;
        }
    }

    /** Nothing is enabled without the user's yes. */
    private static void askToEnable(ListPreference list, ComponentName name, String value) {
        Context context = list.getContext();
        PackageManager pm = context.getPackageManager();
        CharSequence label;
        try {
            label = pm.getApplicationInfo(name.getPackageName(), 0).loadLabel(pm);
        } catch (PackageManager.NameNotFoundException e) {
            return;
        }
        new AlertDialog.Builder(context)
                .setMessage(context.getString(R.string.card_enable, label))
                .setNegativeButton(android.R.string.cancel, null)
                .setPositiveButton(R.string.card_enable_yes, (dialog, which) -> {
                    pm.setApplicationEnabledSetting(name.getPackageName(),
                            PackageManager.COMPONENT_ENABLED_STATE_ENABLED, 0);
                    pin(context, name);
                    list.setValue(value);  // saved: CardHost binds
                    Intent open = pm.getLaunchIntentForPackage(name.getPackageName());
                    if (open != null) context.startActivity(open);
                })
                .show();
    }

    private static String certificate(PackageManager pm, String packageName) {
        try {
            PackageInfo info = pm.getPackageInfo(packageName,
                    PackageManager.GET_SIGNING_CERTIFICATES);
            return hex(MessageDigest.getInstance("SHA-256")
                    .digest(info.signingInfo.getApkContentsSigners()[0].toByteArray()));
        } catch (PackageManager.NameNotFoundException | NoSuchAlgorithmException e) {
            return "";
        }
    }

    private static String hex(byte[] data) {
        char[] digits = "0123456789abcdef".toCharArray();
        char[] out = new char[data.length * 2];
        for (int i = 0; i < data.length; i++) {
            out[i * 2] = digits[(data[i] >> 4) & 15];
            out[i * 2 + 1] = digits[data[i] & 15];
        }
        return new String(out);
    }

    private static byte[] bytes(String hex) {
        byte[] out = new byte[hex.length() / 2];
        for (int i = 0; i < out.length; i++) {
            out[i] = (byte) Integer.parseInt(hex.substring(i * 2, i * 2 + 2), 16);
        }
        return out;
    }
}
