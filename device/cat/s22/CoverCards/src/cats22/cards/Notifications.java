/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cards;

import android.app.Notification;
import android.content.ComponentName;
import android.content.SharedPreferences;
import android.graphics.drawable.Drawable;
import android.media.MediaMetadata;
import android.media.session.MediaController;
import android.media.session.MediaSessionManager;
import android.media.session.PlaybackState;
import android.service.notification.NotificationListenerService;
import android.service.notification.StatusBarNotification;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/** Counts notifications and reads the playing song. No text is kept. */
public class Notifications extends NotificationListenerService {
    static Notifications sInstance;

    private Set<String> mKeys = new HashSet<>();

    /** Icons (one per app) and the number of notifications worth showing. */
    static final class Summary {
        final List<Drawable> icons = new ArrayList<>();
        int count;
    }

    @Override public void onListenerConnected() {
        sInstance = this;
        for (StatusBarNotification item : wanted()) mKeys.add(item.getKey());
        changed(false);
    }

    @Override public void onListenerDisconnected() {
        sInstance = null;
        changed(false);
    }

    @Override public void onNotificationPosted(StatusBarNotification posted) {
        boolean fresh = false;
        for (StatusBarNotification item : wanted()) {
            if (item.getKey().equals(posted.getKey())) fresh = mKeys.add(item.getKey());
        }
        changed(fresh);
    }

    @Override public void onNotificationRemoved(StatusBarNotification removed) {
        mKeys.remove(removed.getKey());
        changed(false);
    }

    private void changed(boolean fresh) {
        if (CardService.sInstance != null) CardService.sInstance.onNotifications(fresh);
    }

    /** Skips ongoing ones, group summaries and whatever Do Not Disturb hides. */
    private List<StatusBarNotification> wanted() {
        List<StatusBarNotification> out = new ArrayList<>();
        StatusBarNotification[] all;
        RankingMap ranking;
        try {
            all = getActiveNotifications();
            ranking = getCurrentRanking();
        } catch (SecurityException e) {
            return out;
        }
        if (all == null || ranking == null) return out;
        Ranking rank = new Ranking();
        SharedPreferences prefs = Settings.prefs(this);
        Set<String> chosen = prefs.getBoolean(Settings.ALL_APPS, true)
                ? null : prefs.getStringSet(Settings.APPS, new HashSet<>());
        for (StatusBarNotification item : all) {
            if (item.isOngoing()
                    || (item.getNotification().flags & Notification.FLAG_GROUP_SUMMARY) != 0) {
                continue;
            }
            if (chosen != null && !chosen.contains(item.getPackageName())) continue;
            if (ranking.getRanking(item.getKey(), rank) && (!rank.matchesInterruptionFilter()
                    || rank.getImportance() < android.app.NotificationManager.IMPORTANCE_DEFAULT)) {
                continue;
            }
            out.add(item);
        }
        return out;
    }

    int count() {
        return wanted().size();
    }

    /** Messages or lines inside one notification, at least one. */
    private static int unread(Notification notification) {
        Object[] messages = notification.extras.getParcelableArray(Notification.EXTRA_MESSAGES,
                android.os.Parcelable.class);
        CharSequence[] lines = notification.extras.getCharSequenceArray(
                Notification.EXTRA_TEXT_LINES);
        if (messages != null && messages.length > 0) return messages.length;
        return lines != null && lines.length > 0 ? lines.length : 1;
    }

    Summary summary() {
        Summary summary = new Summary();
        Map<String, Boolean> apps = new HashMap<>();
        for (StatusBarNotification item : wanted()) {
            summary.count += unread(item.getNotification());
            if (apps.put(item.getPackageName(), true) != null) continue;
            Drawable icon = item.getNotification().getSmallIcon().loadDrawable(this);
            if (icon != null) summary.icons.add(icon.mutate());
        }
        return summary;
    }

    /** The player to control: the playing one, otherwise the most recent. */
    MediaController player() {
        try {
            List<MediaController> all = getSystemService(MediaSessionManager.class)
                    .getActiveSessions(new ComponentName(this, Notifications.class));
            for (MediaController controller : all) {
                PlaybackState state = controller.getPlaybackState();
                if (state != null && state.getState() == PlaybackState.STATE_PLAYING) {
                    return controller;
                }
            }
            return all.isEmpty() ? null : all.get(0);
        } catch (SecurityException e) {
            return null;
        }
    }

    /** The title of what is playing now, or null. */
    String playing() {
        try {
            MediaSessionManager sessions = getSystemService(MediaSessionManager.class);
            for (MediaController controller : sessions.getActiveSessions(
                    new ComponentName(this, Notifications.class))) {
                PlaybackState state = controller.getPlaybackState();
                if (state == null || state.getState() != PlaybackState.STATE_PLAYING) continue;
                MediaMetadata data = controller.getMetadata();
                CharSequence title = data == null ? null
                        : data.getText(MediaMetadata.METADATA_KEY_TITLE);
                if (title == null) return "";
                CharSequence artist = data.getText(MediaMetadata.METADATA_KEY_ARTIST);
                return artist == null || artist.length() == 0
                        ? title.toString() : title + " · " + artist;
            }
        } catch (SecurityException e) {
            return null;
        }
        return null;
    }
}
