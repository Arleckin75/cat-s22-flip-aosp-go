/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cover;

import android.Manifest;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.hardware.input.InputManager;
import android.media.AudioManager;
import android.os.SystemClock;
import android.telecom.TelecomManager;
import android.util.Log;
import android.view.InputDevice;
import android.view.KeyCharacterMap;
import android.view.KeyEvent;

/** Hold the speaker key in a call to change route; keep Menu outside calls. */
final class SpeakerActions extends BroadcastReceiver {
    static final String ACTION = "cats22.cover.action.SPEAKER_KEY";

    static void start(Context context) {
        context.registerReceiver(new SpeakerActions(), new IntentFilter(ACTION),
                Manifest.permission.STATUS_BAR_SERVICE, null, Context.RECEIVER_EXPORTED);
    }

    @Override public void onReceive(Context context, Intent intent) {
        AudioManager audio = context.getSystemService(AudioManager.class);
        TelecomManager telecom = context.getSystemService(TelecomManager.class);
        try {
            if (telecom.isInCall() || audio.getMode() == AudioManager.MODE_IN_COMMUNICATION) {
                audio.setSpeakerphoneOn(!audio.isSpeakerphoneOn());
                return;
            }
            // A trusted, package-targeted framework broadcast is the only input.
            // Inject a distinct Menu event, never another macro (which would recurse).
            long now = SystemClock.uptimeMillis();
            for (int action : new int[] {KeyEvent.ACTION_DOWN, KeyEvent.ACTION_UP}) {
                context.getSystemService(InputManager.class).injectInputEvent(new KeyEvent(now, now, action,
                        KeyEvent.KEYCODE_MENU, 0, 0, KeyCharacterMap.VIRTUAL_KEYBOARD, 0,
                        KeyEvent.FLAG_FROM_SYSTEM, InputDevice.SOURCE_KEYBOARD),
                        InputManager.INJECT_INPUT_EVENT_MODE_ASYNC);
            }
        } catch (RuntimeException e) {
            Log.w("CatS22Cover", "speaker key", e);
        }
    }
}
