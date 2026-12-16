/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cover;

import android.app.Notification;
import android.service.notification.NotificationListenerService;
import android.service.notification.StatusBarNotification;

/** Only alarm activity is exported to the renderer; no notification text. */
public final class CoverNotifications extends NotificationListenerService {
    private static volatile boolean sFiring;
    private static volatile Runnable sObserver;

    static void setObserver(Runnable observer) { sObserver = observer; }
    static boolean isAlarmFiring() { return sFiring; }

    private void refresh() {
        boolean firing = false;
        StatusBarNotification[] all = getActiveNotifications();
        if (all != null) for (StatusBarNotification item : all) {
            Notification n = item.getNotification();
            firing |= Notification.CATEGORY_ALARM.equals(n.category)
                    && (n.fullScreenIntent != null || (n.flags & Notification.FLAG_INSISTENT) != 0);
        }
        publish(firing);
    }

    private static void publish(boolean firing) {
        sFiring = firing;
        Runnable observer = sObserver;
        if (observer != null) observer.run();
    }

    @Override public void onListenerConnected() { refresh(); }
    @Override public void onListenerDisconnected() { publish(false); }
    @Override public void onNotificationPosted(StatusBarNotification notification) { refresh(); }
    @Override public void onNotificationRemoved(StatusBarNotification notification) { refresh(); }
}
