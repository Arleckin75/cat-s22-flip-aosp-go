/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cards;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

public class TimerReceiver extends BroadcastReceiver {
    @Override public void onReceive(Context context, Intent intent) {
        if (CardService.ACTION_STOP.equals(intent.getAction())) {
            if (CardService.sInstance != null) CardService.sInstance.stopAlarm();
            return;
        }
        // An exact alarm may start a service; this also works if it is not bound.
        context.startService(new Intent(context, CardService.class)
                .setAction(CardService.ACTION_ALARM));
    }
}
