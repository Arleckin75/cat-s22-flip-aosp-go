/*
 * Copyright (C) 2026 The CAT S22 Flip AOSP Go project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

/* Keypad cleaner for the CAT S22 Flip.
 *
 * The matrix keypad (soc:matrix_keypad) chatters: one press can arrive as
 * several press/release pairs. This daemon grabs the device, drops edges that
 * follow the last accepted edge of the same key within DEBOUNCE_MS, and
 * re-emits the result through a uinput device named "Cat_Keypad_Clean"
 * (Generic.kl applies to it).
 *
 * Two keys have no useful Android meaning and are translated on release:
 *   - speaker key (KEY_MICMUTE): short press Tab, hold 800ms sends MACRO3
 *     for context-sensitive speakerphone/Menu handling in the cover app;
 *   - programmable key (KEY_NUMERIC_B, CAT "PTT"): short press KEY_MACRO1,
 *     long press KEY_MACRO2; the framework hands both to the cover app.
 *
 * Exit codes (init restarts the service): 1 keypad not found, 2 no uinput,
 * 3 uinput setup failed, 4 grab failed, 5 read error.
 */
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <sys/ioctl.h>
#include <linux/input.h>
#include <linux/uinput.h>

#define SOURCE_NAME "soc:matrix_keypad"
#define CLEAN_NAME "Cat_Keypad_Clean"
#define DEBOUNCE_MS 120
#define LONG_PRESS_MS 500

#define BITS_PER_LONG_ (8 * sizeof(unsigned long))
#define NLONGS(n) (((n) + BITS_PER_LONG_ - 1) / BITS_PER_LONG_)

struct key_state {
    unsigned char down;      /* accepted state forwarded to Android */
    long long changed_ms;    /* time of the last accepted edge */
    long long pressed_ms;    /* time of the accepted press (long-press keys) */
};

static struct key_state keys[KEY_CNT];

static long long now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (long long)ts.tv_sec * 1000 + ts.tv_nsec / 1000000;
}

static int test_bit(const unsigned long *bits, int n) {
    return (bits[n / BITS_PER_LONG_] >> (n % BITS_PER_LONG_)) & 1;
}

static int find_source(void) {
    for (int i = 0; i < 64; ++i) {
        char path[32];
        char name[128] = {0};
        snprintf(path, sizeof(path), "/dev/input/event%d", i);
        int fd = open(path, O_RDONLY | O_CLOEXEC);
        if (fd < 0) continue;
        if (ioctl(fd, EVIOCGNAME(sizeof(name) - 1), name) >= 0 && strcmp(name, SOURCE_NAME) == 0)
            return fd;
        close(fd);
    }
    return -1;
}

static void send_event(int ui, int type, int code, int value) {
    struct input_event ev;
    memset(&ev, 0, sizeof(ev));
    ev.type = type;
    ev.code = code;
    ev.value = value;
    if (write(ui, &ev, sizeof(ev)) < 0) {
        /* uinput is non-blocking; a dropped event is better than a stall */
    }
}

static void send_key(int ui, int code, int value) {
    send_event(ui, EV_KEY, code, value);
    send_event(ui, EV_SYN, SYN_REPORT, 0);
}

static void tap(int ui, int code) {
    send_key(ui, code, 1);
    send_key(ui, code, 0);
}

/* Creates the clean device with the source's keys plus the translated ones. */
static int create_clean(int src) {
    int ui = open("/dev/uinput", O_WRONLY | O_NONBLOCK | O_CLOEXEC);
    if (ui < 0) return -2;

    unsigned long bits[NLONGS(KEY_CNT)];
    memset(bits, 0, sizeof(bits));
    ioctl(src, EVIOCGBIT(EV_KEY, sizeof(bits)), bits);

    ioctl(ui, UI_SET_EVBIT, EV_KEY);
    ioctl(ui, UI_SET_EVBIT, EV_SYN);
    for (int code = 0; code < KEY_CNT; ++code)
        if (test_bit(bits, code)) ioctl(ui, UI_SET_KEYBIT, code);
    static const int extra[] = {KEY_TAB, KEY_MENU, KEY_MACRO1, KEY_MACRO2, KEY_MACRO3};
    for (unsigned i = 0; i < sizeof(extra) / sizeof(extra[0]); ++i)
        ioctl(ui, UI_SET_KEYBIT, extra[i]);

    struct uinput_user_dev dev;
    memset(&dev, 0, sizeof(dev));
    strncpy(dev.name, CLEAN_NAME, sizeof(dev.name) - 1);
    /* Same identity as earlier builds, so Android keeps classifying the
     * keypad the same way (Generic.kl, same input device settings). */
    dev.id.bustype = BUS_USB;
    dev.id.vendor = 0x18d1;
    dev.id.product = 0x0001;
    if (write(ui, &dev, sizeof(dev)) != sizeof(dev) || ioctl(ui, UI_DEV_CREATE) < 0) {
        close(ui);
        return -3;
    }
    return ui;
}

/* Returns 1 if the edge is accepted (a real change of the key's state). */
static int debounce(int code, int value, long long t) {
    struct key_state *k = &keys[code];
    int down = value != 0;
    if (down == k->down) return 0;                       /* repeat or stray release */
    /* Chatter shows as a new press right after a release. A release of a
     * pressed key is always accepted, or a quick tap would stay held. */
    if (down && k->changed_ms && t - k->changed_ms < DEBOUNCE_MS) return 0;
    k->down = down;
    k->changed_ms = t;
    if (down) k->pressed_ms = t;
    return 1;
}

static void handle_key(int ui, int code, int value, long long t) {
    if (value == 2) return;  /* autorepeat: Android generates its own */
    if (!debounce(code, value, t)) return;

    int short_code, long_code;
    if (code == KEY_MICMUTE) {
        short_code = KEY_TAB;
        long_code = KEY_MACRO3;
    } else if (code == KEY_NUMERIC_B) {
        short_code = KEY_MACRO1;
        long_code = KEY_MACRO2;
    } else {
        send_key(ui, code, value);
        return;
    }
    if (value == 0) {
        int threshold = code == KEY_MICMUTE ? 800 : LONG_PRESS_MS;
        tap(ui, t - keys[code].pressed_ms >= threshold ? long_code : short_code);
    }
}

int main(void) {
    int src = find_source();
    if (src < 0) return 1;
    int ui = create_clean(src);
    if (ui < 0) return -ui;
    /* Give the input framework time to add the new device before grabbing. */
    usleep(300 * 1000);
    if (ioctl(src, EVIOCGRAB, 1) < 0) return 4;

    for (;;) {
        struct input_event ev;
        ssize_t n = read(src, &ev, sizeof(ev));
        if (n != sizeof(ev)) {
            if (n < 0 && errno == EINTR) continue;
            return 5;  /* exiting releases the grab; init restarts us */
        }
        if (ev.type == EV_KEY && ev.code < KEY_CNT)
            handle_key(ui, ev.code, ev.value, now_ms());
        /* EV_SYN and EV_MSC from the source are not forwarded: every key we
         * send is followed by its own SYN_REPORT. */
    }
}
