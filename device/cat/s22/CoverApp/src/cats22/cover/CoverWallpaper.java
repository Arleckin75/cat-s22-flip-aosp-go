/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cover;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Matrix;
import android.media.ExifInterface;
import android.net.Uri;
import android.util.Log;
import java.io.File;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;

/**
 * Copy only a bounded, cropped 128x128 RGB565 image into credential-encrypted
 * storage: the user's photo is not readable, or shown, before the first unlock.
 */
final class CoverWallpaper {
    /** Call once the user is unlocked. */
    static void restore(Context context) {
        File file = new File(context.createCredentialProtectedStorageContext().getFilesDir(),
                "wallpaper.txt");
        try {
            // Earlier builds kept the picture in device-protected storage.
            File old = new File(context.createDeviceProtectedStorageContext().getFilesDir(),
                    "wallpaper.txt");
            if (old.isFile()) {
                if (!file.isFile()) Files.copy(old.toPath(), file.toPath());
                Files.delete(old.toPath());
            }
            if (!file.isFile()) return;
            if (file.length() == 65536) CoverLink.update("wallpaper.txt",
                    new String(Files.readAllBytes(file.toPath()), StandardCharsets.US_ASCII));
        } catch (Exception e) { Log.w("CatS22Cover", "restore wallpaper", e); }
    }

    static void save(Context context, Uri uri) throws Exception {
        BitmapFactory.Options options = new BitmapFactory.Options();
        options.inJustDecodeBounds = true;
        try (InputStream input = context.getContentResolver().openInputStream(uri)) {
            BitmapFactory.decodeStream(input, null, options);
        }
        if (options.outWidth <= 0 || options.outHeight <= 0) throw new IllegalArgumentException("image");
        options.inSampleSize = 1;
        while (Math.max(options.outWidth, options.outHeight) / options.inSampleSize > 512) {
            options.inSampleSize *= 2;
        }
        options.inJustDecodeBounds = false;
        Bitmap decoded;
        try (InputStream input = context.getContentResolver().openInputStream(uri)) {
            decoded = BitmapFactory.decodeStream(input, null, options);
        }
        if (decoded == null) throw new IllegalArgumentException("image");
        int orientation = ExifInterface.ORIENTATION_NORMAL;
        try (InputStream input = context.getContentResolver().openInputStream(uri)) {
            orientation = new ExifInterface(input).getAttributeInt(ExifInterface.TAG_ORIENTATION,
                    ExifInterface.ORIENTATION_NORMAL);
        } catch (java.io.IOException ignored) { /* formats without EXIF */ }
        Matrix transform = new Matrix();
        switch (orientation) {
            case ExifInterface.ORIENTATION_FLIP_HORIZONTAL: transform.setScale(-1, 1); break;
            case ExifInterface.ORIENTATION_ROTATE_180: transform.setRotate(180); break;
            case ExifInterface.ORIENTATION_FLIP_VERTICAL: transform.setScale(1, -1); break;
            case ExifInterface.ORIENTATION_TRANSPOSE:
                transform.setRotate(90); transform.postScale(-1, 1); break;
            case ExifInterface.ORIENTATION_ROTATE_90: transform.setRotate(90); break;
            case ExifInterface.ORIENTATION_TRANSVERSE:
                transform.setRotate(270); transform.postScale(-1, 1); break;
            case ExifInterface.ORIENTATION_ROTATE_270: transform.setRotate(270); break;
            default: break;
        }
        if (!transform.isIdentity()) {
            Bitmap upright = Bitmap.createBitmap(decoded, 0, 0, decoded.getWidth(),
                    decoded.getHeight(), transform, true);
            if (upright != decoded) decoded.recycle();
            decoded = upright;
        }
        int side = Math.min(decoded.getWidth(), decoded.getHeight());
        Bitmap square = Bitmap.createBitmap(decoded, (decoded.getWidth() - side) / 2,
                (decoded.getHeight() - side) / 2, side, side);
        Bitmap image = Bitmap.createScaledBitmap(square, 128, 128, true);
        int[] pixels = new int[128 * 128];
        image.getPixels(pixels, 0, 128, 0, 0, 128, 128);
        char[] result = new char[pixels.length * 4];
        final char[] hex = "0123456789abcdef".toCharArray();
        for (int i = 0; i < pixels.length; ++i) {
            int p = pixels[i];
            int alpha = p >>> 24;
            int red = ((p >> 16) & 255) * alpha / 255;
            int green = ((p >> 8) & 255) * alpha / 255;
            int blue = (p & 255) * alpha / 255;
            int rgb = (red >> 3) << 11 | (green >> 2) << 5 | (blue >> 3);
            for (int n = 0; n < 4; ++n) result[i * 4 + n] = hex[(rgb >> (12 - n * 4)) & 15];
        }
        Config.atomicWrite(context, "wallpaper.txt", new String(result));
        if (image != square) image.recycle();
        if (square != decoded) square.recycle();
        decoded.recycle();
    }
}
