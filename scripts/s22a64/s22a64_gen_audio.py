#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Make the S22 mixer_paths.xml and audio_platform_info_intcodec.xml from the
open (BSD-3, Linux Foundation) Mi-Thorium ulysse files.

usage: s22a64_gen_audio.py <ulysse mixer_paths> <ulysse platform_info> <out dir>
(Mi-Thorium device-Mi8937: audio/mixer_paths/ulysse_mixer_paths_mtp.xml and
audio/platform_info/ulysse_audio_platform_info_intcodec.xml; output goes to
device/cat/s22a64/audio)
"""
import re
import sys
import xml.dom.minidom

MIXER_NOTE = """<!--
    CAT S22 Flip (s22a64): made from ulysse_mixer_paths_mtp.xml of the
    Mi-Thorium device-Mi8937 tree (above licence) by the CAT S22 Flip AOSP
    project. Changes:
    - controls that the S22 4.19 kernel does not have are removed;
    - playback and call usecases go to QUIN_MI2S_RX (the aw881xx speaker
      amplifier); a "<usecase> handset" copy of each keeps PRI_MI2S_RX (the
      internal codec, earpiece);
    - the "speaker" device path is empty: the amplifier is on QUIN_MI2S_RX,
      not on the codec's speaker output;
    - "speaker-mic" uses ADC3 and "voice-speaker-mic" uses "speaker-mic";
    - "hfp-sco" does not send Bluetooth audio to PRI_MI2S_RX;
    - a "voice-hac-handset" device path (the earpiece).
-->
"""

PINFO_NOTE = """<!--
    CAT S22 Flip (s22a64): made from ulysse_audio_platform_info_intcodec.xml
    of the Mi-Thorium device-Mi8937 tree (above licence) by the CAT S22 Flip
    AOSP project. Change: the earpiece devices (handset, voice, HAC, TTY
    HCO) get the backend "handset", so the audio HAL uses the
    "<usecase> handset" paths of mixer_paths.xml.
-->
"""

# Controls of the ulysse file that the S22 4.19 kernel does not have
# (tinymix on the phone, 2026-12-05).
MISSING = {
    "HP ANALOG SWITCH",
    "HPHL Volume",
    "HPHR Volume",
    "INTERNAL_BT_SCO_RX Audio Mixer Multimedia6",
    "MI2S_DL_HL Switch",
    "MultiMedia8 Mixer TERT_MI2S_TX",
    "PRI_MI2S_RX Port Mixer INT_BT_SCO_TX",
    "RX1 MIX2 INP2",
    "RX2 MIX2 INP2",
    "SPK PA GPIO Switch",
    "SpkrMono BOOST Switch",
    "SpkrMono VISENSE Switch",
    "SpkrMono WSA_RDAC",
}

ROUTE = re.compile(r'<ctl name="PRI_MI2S_RX(?: Audio Mixer MultiMedia\d+|_Voice Mixer [^"]+)"')
CTL = re.compile(r'<ctl name="([^"]+)"')
PATH_OPEN = re.compile(r'^(\s*)<path name="([^"]+)">\s*$')
PATH_END = re.compile(r'^\s*</path>\s*$')

HANDSET_DEVICES = ("SND_DEVICE_OUT_HANDSET", "SND_DEVICE_OUT_VOICE_HANDSET",
                   "SND_DEVICE_OUT_VOICE_HAC_HANDSET",
                   "SND_DEVICE_OUT_VOICE_TTY_HCO_HANDSET")


def insert_note(text, note):
    i = text.index("-->") + len("-->\n")
    return text[:i] + note + text[i:]


def mixer(src):
    lines = open(src, encoding="iso-8859-1").read().splitlines(keepends=True)
    out = []
    i = 0
    while i < len(lines):
        line = lines[i]
        m = CTL.search(line)
        if m and m.group(1) in MISSING:
            i += 1
            continue
        p = PATH_OPEN.match(line)
        if not p:
            out.append(line)
            i += 1
            continue
        # one whole <path> block (paths are not nested as blocks)
        j = i + 1
        while not PATH_END.match(lines[j]):
            j += 1
        indent, name = p.group(1), p.group(2)
        body = [l for l in lines[i + 1:j]
                if not (CTL.search(l) and CTL.search(l).group(1) in MISSING)]
        end = lines[j]
        if name == "speaker":
            out += [line, end]
        elif name == "speaker-mic":
            out += [line, '        <path name="adc3" />\n',
                    '        <ctl name="IIR1 INP1 MUX" value="DEC1" />\n', end]
        elif name == "hfp-sco":
            out += [line] + [l for l in body if "PRI_MI2S_RX Port Mixer" not in l] + [end]
        elif name == "voice-handset":
            out += [line] + body + [end, "\n",
                    '%s<path name="voice-hac-handset">\n' % indent,
                    '        <path name="handset" />\n', end]
        elif name == "voice-speaker-mic":
            out += [line, '        <path name="speaker-mic" />\n', end]
        elif " " not in name and any(ROUTE.search(l) for l in body):
            quin = [ROUTE.sub(lambda mm: mm.group(0).replace(
                "PRI_MI2S_RX", "QUIN_MI2S_RX", 1), l) for l in body]
            out += [line] + quin + [end, "\n",
                    '%s<path name="%s handset">\n' % (indent, name)] + body + [end]
        else:
            out += [line] + body + [end]
        i = j + 1
    text = insert_note("".join(out), MIXER_NOTE)
    left = set(CTL.findall(text)) & MISSING
    assert not left, left
    return text


def pinfo(src):
    text = open(src, encoding="iso-8859-1").read()
    for dev in HANDSET_DEVICES:
        assert 'name="%s" backend=' % dev not in text, dev
    add = "".join('        <device name="%s" backend="handset" interface="PRI_MI2S_RX"/>\n'
                  % d for d in HANDSET_DEVICES)
    k = text.index("    </backend_names>")
    text = text[:k] + add + text[k:]
    k = text.index("<audio_platform_info>")
    return text[:k] + PINFO_NOTE + text[k:]


def main():
    mp, pi, outdir = sys.argv[1:4]
    for name, text in (("mixer_paths.xml", mixer(mp)),
                       ("audio_platform_info_intcodec.xml", pinfo(pi))):
        dst = "%s/%s" % (outdir, name)
        with open(dst, "w", encoding="iso-8859-1", newline="\n") as f:
            f.write(text)
        xml.dom.minidom.parse(dst)
        print("ok", dst)


if __name__ == "__main__":
    main()
