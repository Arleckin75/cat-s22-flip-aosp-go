package cats22.cover;

import android.net.LocalSocket;
import android.net.LocalSocketAddress;
import android.util.Log;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;

/**
 * Sends config and state to cat_s22_cover over its init socket
 * (/dev/socket/cat_s22_cover, SOCK_SEQPACKET): one message per update, first
 * line "config" or "state", then the key=value lines. The service runs as the
 * system user and cannot read this app's private files.
 *
 * The connection is kept open; when the service (re)starts or the connection
 * drops, the link reconnects and sends both again.
 */
final class CoverLink {
    private static final String TAG = "CatS22Cover";
    private static final String SOCKET = "cat_s22_cover";
    private static final long RETRY_MS = 2000;

    private static final Object sLock = new Object();
    private static String sConfig;
    private static String sState;
    private static String sWallpaper = "";
    private static boolean sWallpaperDirty;
    private static boolean sConfigDirty, sStateDirty;
    private static String sCard;  // pending only: a card is never replayed
    private static boolean sConnected;
    private static int sGeneration;  // ignores a late hang-up of an old socket
    private static Thread sThread;

    private CoverLink() {}

    /** Queues the latest content of config.txt or state.txt for the service. */
    static void update(String name, String content) {
        synchronized (sLock) {
            if ("config.txt".equals(name)) { sConfig = content; sConfigDirty = true; }
            else if ("state.txt".equals(name)) { sState = content; sStateDirty = true; }
            else if ("wallpaper.txt".equals(name)) { sWallpaper = content; sWallpaperDirty = true; }
            else return;
            wake();
        }
    }

    /** Queues a card picture (see CardHost); an empty string removes it. */
    static void card(String content) {
        synchronized (sLock) {
            sCard = content;
            wake();
        }
    }

    private static void wake() {  // holds sLock
        if (sThread == null) {
            sThread = new Thread(CoverLink::run, "CoverLink");
            sThread.setDaemon(true);
            sThread.start();
        }
        sLock.notifyAll();
    }

    private static void run() {
        while (true) {
            try (LocalSocket socket = new LocalSocket(LocalSocket.SOCKET_SEQPACKET)) {
                socket.connect(new LocalSocketAddress(SOCKET,
                        LocalSocketAddress.Namespace.RESERVED));
                OutputStream out = socket.getOutputStream();
                InputStream in = socket.getInputStream();
                final int generation;
                synchronized (sLock) {
                    generation = ++sGeneration;
                    sConnected = true;
                    // A new connection gets everything: the service may be new.
                    sConfigDirty = sConfig != null;
                    sStateDirty = sState != null;
                    sWallpaperDirty = true;
                    sCard = null;
                }
                Thread watcher = new Thread(() -> watch(in, generation), "CoverLinkWatch");
                watcher.setDaemon(true);
                watcher.start();
                Log.i(TAG, "connected to " + SOCKET);
                while (true) {
                    String config, state, wallpaper, card;
                    synchronized (sLock) {
                        while (sConnected && !sConfigDirty && !sStateDirty && !sWallpaperDirty
                                && sCard == null) sLock.wait();
                        if (!sConnected) break;
                        config = sConfigDirty ? sConfig : null;
                        state = sStateDirty ? sState : null;
                        wallpaper = sWallpaperDirty ? sWallpaper : null;
                        sWallpaperDirty = false;
                        card = sCard;
                        sCard = null;
                        sConfigDirty = sStateDirty = false;
                    }
                    // Each write() on a SEQPACKET socket is one message.
                    if (config != null) out.write(message("config", config));
                    if (state != null) out.write(message("state", state));
                    if (wallpaper != null) out.write(message("wallpaper", wallpaper));
                    if (card != null) out.write(message("card", card));
                }
            } catch (IOException e) {
                Log.i(TAG, SOCKET + ": " + e.getMessage());
            } catch (InterruptedException e) {
                return;
            }
            synchronized (sLock) { sConnected = false; }
            try {
                Thread.sleep(RETRY_MS);
            } catch (InterruptedException e) {
                return;
            }
        }
    }

    /** The service never writes; read() returns when it closes the socket. */
    private static void watch(InputStream in, int generation) {
        try {
            while (in.read() >= 0) { /* nothing is expected */ }
        } catch (IOException ignored) {
        }
        synchronized (sLock) {
            if (generation != sGeneration) return;
            sConnected = false;
            sLock.notifyAll();
        }
    }

    private static byte[] message(String kind, String content) {
        return (kind + "\n" + content).getBytes(StandardCharsets.UTF_8);
    }
}
