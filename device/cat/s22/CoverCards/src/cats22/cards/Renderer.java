/* Copyright 2026 CAT S22 port contributors. SPDX-License-Identifier: Apache-2.0 */
package cats22.cards;

import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;

import java.util.Locale;

/** Draws the 128x128 cards. Every picture and digit here is our own "lamps". */
final class Renderer {
    static final int SIZE = 128;
    private static final int WHITE = Color.WHITE;
    private static final int DIM = Color.rgb(150, 150, 150);
    private static final int OFF = Color.rgb(50, 50, 50);
    private static final int AMBER = Color.rgb(255, 179, 64);
    private static final int RED = Color.rgb(240, 80, 70);

    /* 5x7 digits and the colon. */
    private static final String[] GLYPHS = {
        ".###.#...##..###.#.###..##...#.###.",   // 0
        "..#...##....#....#....#....#...###.",   // 1
        ".###.#...#....#...#...#...#...#####",   // 2
        "#####...#...#.....#.....##...#.###.",   // 3
        "...#...##..#.#.#..#.#####...#....#.",   // 4
        "######....####.....#....##...#.###.",   // 5
        "..##..#...#....####.#...##...#.###.",   // 6
        "#####....#...#...#...#....#....#...",   // 7
        ".###.#...##...#.###.#...##...#.###.",   // 8
        ".###.#...##...#.####....#...#..##..",   // 9
    };
    private static final String COLON = ".....#..............#.......";  // 4x7
    private static final String NOTE =
            "...####..." + "...####..." + "...#..#..." + "...#..#..." + "...#..#..."
            + ".###.###.." + "####.###.." + ".##...#...";
    private static final String BELL =
            "....##...." + "..######.." + "..######.." + "..######.." + ".########."
            + "##########" + "....##....";

    /* 12x12 pictures, our own. Order matches R.array.faces. */
    private static final String[] FACES = {
        // heart
        "............"
                + "..##....##.."
                + ".####..####."
                + "############"
                + "############"
                + "############"
                + ".##########."
                + "..########.."
                + "...######..."
                + "....####...."
                + ".....##....."
                + "............",
        // happy
        "............"
                + "............"
                + "..##....##.."
                + "..##....##.."
                + "............"
                + "............"
                + ".#........#."
                + ".##......##."
                + "..##....##.."
                + "...######..."
                + "....####...."
                + "............",
        // sad
        "............"
                + "............"
                + "..##....##.."
                + "..##....##.."
                + "............"
                + "............"
                + "............"
                + "....####...."
                + "...######..."
                + "..##....##.."
                + ".##......##."
                + "............",
        // cool
        "............"
                + "............"
                + "############"
                + ".####..####."
                + ".####..####."
                + "..##....##.."
                + "............"
                + "............"
                + "...#....#..."
                + "....####...."
                + "............"
                + "............",
        // wink
        "............"
                + "............"
                + "..##........"
                + "..##...####."
                + "............"
                + "............"
                + ".#........#."
                + ".##......##."
                + "..##....##.."
                + "...######..."
                + "............"
                + "............",
        // angry
        "............"
                + ".#........#."
                + ".###....###."
                + "...##..##..."
                + "..##....##.."
                + "..##....##.."
                + "............"
                + "............"
                + "...######..."
                + "..##....##.."
                + ".#........#."
                + "............",
        // shock
        "............"
                + "..##....##.."
                + ".#..#..#..#."
                + ".#..#..#..#."
                + "..##....##.."
                + "............"
                + "....####...."
                + "...##..##..."
                + "...#....#..."
                + "...##..##..."
                + "....####...."
                + "............",
        // sleepy
        "........####"
                + "..........#."
                + ".........#.."
                + "........####"
                + ".####......."
                + ".......####."
                + "............"
                + "............"
                + "....####...."
                + "...#....#..."
                + "....####...."
                + "............",
        // silly
        "............"
                + "..##....##.."
                + ".####..#..#."
                + "..##...#..#."
                + "........##.."
                + "............"
                + ".##########."
                + "..#..###.#.."
                + "...######..."
                + "......##...."
                + ".......#...."
                + "............",
    };

    /* Order matches Weather.SUN..STORM. */
    private static final String[] WEATHER = {
        // sun
        ".....##....."
                + ".#...##...#."
                + "..#......#.."
                + "....####...."
                + "...######..."
                + "##.######.##"
                + "##.######.##"
                + "...######..."
                + "....####...."
                + "..#......#.."
                + ".#...##...#."
                + ".....##.....",
        // moon
        "............"
                + ".....####..."
                + "...###......"
                + "..###......."
                + ".####......."
                + ".####......."
                + ".####......."
                + ".#####....#."
                + "..########.."
                + "...######..."
                + "............"
                + "............",
        // partly
        "........#..."
                + "..#.....#..."
                + "...#........"
                + "....###..##."
                + "...#####...."
                + "...##......."
                + "....####...."
                + "...######.#."
                + ".##########."
                + "############"
                + "############"
                + ".##########.",
        // cloud
        "............"
                + "............"
                + ".....###...."
                + "....#####..."
                + "..#########."
                + ".##########."
                + "############"
                + "############"
                + "############"
                + ".##########."
                + "............"
                + "............",
        // rain
        ".....###...."
                + "....#####..."
                + "..########.."
                + ".##########."
                + "############"
                + ".##########."
                + "............"
                + "..#...#...#."
                + ".#...#...#.."
                + "............"
                + "...#...#...."
                + "..#...#.....",
        // snow
        ".....###...."
                + "....#####..."
                + "..########.."
                + ".##########."
                + "############"
                + ".##########."
                + "............"
                + "..#....#...."
                + ".###..###..."
                + "..#....#..#."
                + "....#....###"
                + "..........#.",
        // storm
        ".....###...."
                + "....#####..."
                + "..########.."
                + ".##########."
                + "############"
                + ".##########."
                + ".....###...."
                + "....###....."
                + "...######..."
                + ".....##....."
                + "....##......"
                + "...#........",
    };

    private final Bitmap mBitmap = Bitmap.createBitmap(SIZE, SIZE, Bitmap.Config.ARGB_8888);
    private final Canvas mCanvas = new Canvas(mBitmap);
    private final Paint mPaint = new Paint();
    private final Paint mText = new Paint();  // no smoothing: dots become lamps

    Renderer() {
        mText.setTypeface(Typeface.SANS_SERIF);
    }

    /** A square lamp with a one-pixel gap. */
    private void lamp(int x, int y, int size, int color) {
        mPaint.setColor(color);
        mCanvas.drawRect(x, y, x + size - 1, y + size - 1, mPaint);
    }

    private void pattern(String bits, int columns, int x, int y, int cell, int color) {
        for (int i = 0; i < bits.length(); i++) {
            if (bits.charAt(i) == '#') {
                lamp(x + i % columns * cell, y + i / columns * cell, cell, color);
            }
        }
    }

    /** Digits and ':' centred on the panel. */
    private void number(String text, int y, int cell, int color) {
        int width = 0;
        for (char c : text.toCharArray()) width += (c == ':' ? 5 : 6) * cell;
        int x = (SIZE - width + cell) / 2;
        for (char c : text.toCharArray()) {
            if (c == ':') {
                pattern(COLON, 4, x, y, cell, color);
                x += 5 * cell;
            } else {
                pattern(GLYPHS[c - '0'], 5, x, y, cell, color);
                x += 6 * cell;
            }
        }
    }

    private void clear() {
        mCanvas.drawColor(Color.BLACK);
    }

    /** battery 0..100 and signal 0..4, or -1 to leave them out; date may be null. */
    Bitmap clock(int hour, int minute, boolean hours24, int battery, int signal, String date) {
        clear();
        int shown = hours24 ? hour : (hour + 11) % 12 + 1;
        int cell = date == null ? 8 : 7;
        number(String.format(Locale.ROOT, "%02d", shown), date == null ? 4 : 2, cell, WHITE);
        number(String.format(Locale.ROOT, "%02d", minute), date == null ? 68 : 56, cell, AMBER);
        if (date != null) words(date, 110, 2, WHITE, 0);
        if (battery >= 0) {
            // Ten lamps up the right edge.
            int lit = (battery + 9) / 10;
            for (int i = 0; i < 10; i++) {
                lamp(117, 112 - i * 12, 9, i < lit ? (battery <= 15 ? RED : WHITE) : OFF);
            }
        }
        if (signal >= 0) {
            // Four rising bars up the left edge.
            for (int i = 0; i < 4; i++) {
                for (int j = 0; j <= i; j++) {
                    lamp(1 + i * 5, 24 - j * 6, 5, i < signal ? WHITE : OFF);
                }
            }
        }
        return mBitmap;
    }

    Bitmap face(int index) {
        clear();
        pattern(FACES[Math.floorMod(index, FACES.length)], 12, 4, 4, 10,
                index == 0 ? RED : AMBER);
        return mBitmap;
    }

    Bitmap weather(int mark) {
        clear();
        int color = mark == Weather.SUN || mark == Weather.PARTLY ? AMBER : WHITE;
        pattern(WEATHER[Math.floorMod(mark, WEATHER.length)], 12, 4, 4, 10, color);
        return mBitmap;
    }

    Bitmap timer(long seconds, boolean ringing) {
        clear();
        int color = ringing ? RED : AMBER;
        if (ringing) {
            pattern(BELL, 10, 34, 12, 6, color);
            number("00:00", 72, 4, color);
        } else {
            number(String.format(Locale.ROOT, "%02d", seconds / 3600), 12, 8, WHITE);
            number(String.format(Locale.ROOT, "%02d:%02d", seconds / 60 % 60, seconds % 60),
                    84, 4, color);
        }
        return mBitmap;
    }

    /** offset scrolls, in lamps, a title that is wider than the panel. */
    Bitmap music(String title, int offset) {
        clear();
        pattern(NOTE, 10, 34, 8, 6, WHITE);
        words(title, 68, 4, AMBER, offset);
        return mBitmap;
    }

    /**
     * Text in any alphabet as lamps: drawn tiny without smoothing, then every
     * dot becomes a lamp. Short text is centred, long text scrolls.
     */
    private void words(String text, int y, int cell, int color, int offset) {
        mText.setTextSize(cell > 2 ? 11 : 9);
        mText.setColor(Color.WHITE);
        int width = Math.max(1, Math.min(2048, (int) Math.ceil(mText.measureText(text))));
        Paint.FontMetricsInt metrics = mText.getFontMetricsInt();
        int height = metrics.descent - metrics.ascent;
        Bitmap small = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888);
        new Canvas(small).drawText(text, 0, -metrics.ascent, mText);
        int columns = SIZE / cell;
        boolean scrolls = width > columns;
        int left = scrolls ? -(offset % (width + 8)) : (columns - width) / 2;
        for (int x = 0; x < width; x++) {
            for (int row = 0; row < height; row++) {
                if (Color.alpha(small.getPixel(x, row)) <= 127) continue;
                int column = x + left;
                for (int copy = 0; copy < (scrolls ? 2 : 1); copy++, column += width + 8) {
                    if (column >= 0 && column < columns) {
                        lamp(column * cell, y + row * cell, cell, color);
                    }
                }
            }
        }
        small.recycle();
    }

    /**
     * One app's icon, the total count on top, and a dot per waiting app
     * with the shown one in amber.
     */
    Bitmap notifications(Drawable icon, int count, int index, int apps) {
        clear();
        if (icon == null) {
            pattern(BELL, 10, 34, 30, 6, WHITE);
        } else {
            Bitmap small = Bitmap.createBitmap(16, 16, Bitmap.Config.ARGB_8888);
            icon.setBounds(0, 0, 16, 16);
            icon.draw(new Canvas(small));
            for (int y = 0; y < 16; y++) {
                for (int x = 0; x < 16; x++) {
                    if (Color.alpha(small.getPixel(x, y)) > 96) {
                        lamp(16 + x * 6, 22 + y * 6, 6, WHITE);
                    }
                }
            }
            small.recycle();
        }
        words(count > 9 ? "9+" : String.valueOf(count), -3, 3, AMBER, 0);
        int dots = Math.min(apps, 10);
        for (int i = 0; dots > 1 && i < dots; i++) {
            lamp((SIZE - dots * 9) / 2 + i * 9, 120, 7, i == index % dots ? AMBER : OFF);
        }
        return mBitmap;
    }

    /** The wire format of CardHost: RGB565, high byte first. */
    static byte[] rgb565(Bitmap bitmap) {
        int[] pixels = new int[SIZE * SIZE];
        bitmap.getPixels(pixels, 0, SIZE, 0, 0, SIZE, SIZE);
        byte[] out = new byte[pixels.length * 2];
        for (int i = 0; i < pixels.length; i++) {
            int c = pixels[i];
            int v = (Color.red(c) >> 3) << 11 | (Color.green(c) >> 2) << 5 | Color.blue(c) >> 3;
            out[i * 2] = (byte) (v >> 8);
            out[i * 2 + 1] = (byte) v;
        }
        return out;
    }
}
