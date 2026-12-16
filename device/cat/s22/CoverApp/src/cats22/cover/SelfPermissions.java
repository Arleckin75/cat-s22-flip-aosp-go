package cats22.cover;

import android.content.Context;
import android.content.pm.PackageManager;
import android.os.Process;
import android.os.UserHandle;
import android.util.Log;

/**
 * Grants this app the runtime permissions the cover screen needs.
 *
 * default-permissions-cat-cover.xml grants them only when the default grants
 * run: on the first boot, or after a build with another fingerprint. Builds
 * flashed over an older one without a wipe keep the same fingerprint, so the
 * app started without them. The platform certificate gives it
 * GRANT_RUNTIME_PERMISSIONS; a permission the user or a policy set is left
 * as it is.
 */
final class SelfPermissions {
    private static final String TAG = "CatS22Cover";
    private static final String[] PERMISSIONS = {
            "android.permission.READ_PHONE_STATE",
            "android.permission.READ_CALL_LOG",
            "android.permission.READ_SMS",
            "android.permission.READ_CONTACTS",
            "android.permission.BLUETOOTH_CONNECT",
    };
    private static final int KEEP_FLAGS = PackageManager.FLAG_PERMISSION_USER_SET
            | PackageManager.FLAG_PERMISSION_USER_FIXED
            | PackageManager.FLAG_PERMISSION_POLICY_FIXED;

    private SelfPermissions() {}

    static void grantMissing(Context context) {
        PackageManager pm = context.getPackageManager();
        String pkg = context.getPackageName();
        UserHandle user = Process.myUserHandle();
        for (String perm : PERMISSIONS) {
            if (context.checkSelfPermission(perm) == PackageManager.PERMISSION_GRANTED) continue;
            try {
                if ((pm.getPermissionFlags(perm, pkg, user) & KEEP_FLAGS) != 0) {
                    Log.i(TAG, perm + " was set by the user or a policy; not granted");
                    continue;
                }
                pm.grantRuntimePermission(pkg, perm, user);
                Log.i(TAG, "granted " + perm);
            } catch (RuntimeException e) {
                Log.w(TAG, "grant " + perm + ": " + e.getMessage());
            }
        }
    }
}
