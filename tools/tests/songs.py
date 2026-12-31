"""Makes little song files with titles and covers in every format, to test the reader. Use: python3 songs.py <test folder>/music. Needs a Mac (afconvert).
The loud song for the speed and flashing tests, loud.wav, goes into the test folder itself."""
import io, os, struct, subprocess, sys, wave
import numpy as np
from PIL import Image
D = sys.argv[1]; os.makedirs(D + "/Album/Disc 2", exist_ok=True)
R = 44100
def tone(name, hz, sec):
    t = np.arange(int(R * sec)) / R
    x = (np.sin(2 * np.pi * hz * t) * .02 * 32767).astype("<i2")
    with wave.open(name, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(R); w.writeframes(np.repeat(x, 2).tobytes())
def art(color):
    b = io.BytesIO(); Image.new("RGB", (64, 64), color).save(b, "JPEG"); return b.getvalue()
tone(D + "/plain.wav", 440, 3)
# WAV with an INFO list
d = open(D + "/plain.wav", "rb").read()
info = b"INFO" + b"".join(k + struct.pack("<I", len(v)) + v + b"\0" * (len(v) % 2) for k, v in [(b"INAM", "雨の歌".encode() + b"\0"), (b"IART", b"Test Wav\0")])
d += b"LIST" + struct.pack("<I", len(info)) + info
open(D + "/tagged.wav", "wb").write(d[:4] + struct.pack("<I", len(d) - 8) + d[8:])
# FLAC with title and picture
subprocess.run(["afconvert", "-f", "flac", "-d", "flac", D + "/plain.wav", D + "/x.flac"], check=True)
d = open(D + "/x.flac", "rb").read(); os.remove(D + "/x.flac")
def comment(**k):
    rows = [f"{a}={b}".encode() for a, b in k.items()]
    return struct.pack("<I", 4) + b"test" + struct.pack("<I", len(rows)) + b"".join(struct.pack("<I", len(r)) + r for r in rows)
j = art((200, 30, 90))
pic = struct.pack(">II", 3, 10) + b"image/jpeg" + struct.pack(">I", 0) + struct.pack(">IIII", 64, 64, 24, 0) + struct.pack(">I", len(j)) + j
block = lambda kind, b: bytes([kind]) + struct.pack(">I", len(b))[1:] + b
first = 4 + 4 + 34
open(D + "/Album/02 flac.flac", "wb").write(d[:4] + bytes([0]) + d[5:first] + block(4, comment(TITLE="Neon Flac", ARTIST="Ünï", ALBUM="Night")) + block(6, pic) + d[first:])
# M4A
subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", D + "/plain.wav", D + "/x.m4a"], check=True)
d = open(D + "/x.m4a", "rb").read(); os.remove(D + "/x.m4a")
box = lambda k, b: struct.pack(">I", len(b) + 8) + k + b
data = lambda kind, b: box(b"data", struct.pack(">II", kind, 0) + b)
ilst = box(b"ilst", box(b"\xa9nam", data(1, "Quiet Em Four Ay".encode())) + box(b"\xa9ART", data(1, b"Apple Test")) + box(b"covr", data(13, art((20, 160, 90)))))
meta = box(b"udta", box(b"meta", b"\0\0\0\0" + box(b"hdlr", b"\0" * 8 + b"mdirappl" + b"\0" * 9) + ilst))
at, out = 0, b""
while at < len(d):
    size, kind = struct.unpack(">I", d[at:at + 4])[0], d[at + 4:at + 8]
    part = d[at:at + size]
    if kind == b"moov":
        moov = part
    else:
        out += part
    at += size
# the sound may move when moov moves to the end: correct the table of places
shift = -len(moov) if d.find(b"moov") < d.find(b"mdat") else 0
moov = bytearray(moov); i = moov.find(b"stco")
if i > 0:
    n = struct.unpack(">I", moov[i + 8:i + 12])[0]
    for k in range(n):
        p = i + 12 + k * 4; moov[p:p + 4] = struct.pack(">I", struct.unpack(">I", moov[p:p + 4])[0] + shift)
i = moov.find(b"co64")
if i > 0:
    n = struct.unpack(">I", moov[i + 8:i + 12])[0]
    for k in range(n):
        p = i + 12 + k * 8; moov[p:p + 8] = struct.pack(">Q", struct.unpack(">Q", moov[p:p + 8])[0] + shift)
open(D + "/Album/10 em.m4a", "wb").write(out + box(b"moov", bytes(moov[8:]) + meta))
# MP3: silent frames, with an ID3 tag in two-byte letters
frame = bytes([0xFF, 0xFB, 0x90, 0x00]) + b"\0" * 413
def tag(k, b): return k + struct.pack(">I", len(b)) + b"\0\0" + b
two = lambda s: b"\1" + s.encode("utf-16")
body = tag(b"TIT2", two("夜の電車")) + tag(b"TPE1", b"\0Em Pee Three") + tag(b"APIC", b"\0image/jpeg\0\3\0" + art((30, 60, 220)))
n = len(body); syn = bytes([(n >> 21) & 127, (n >> 14) & 127, (n >> 7) & 127, n & 127])
open(D + "/Album/1 first.mp3", "wb").write(b"ID3\3\0\0" + syn + body + frame * 160)
open(D + "/Album/Disc 2/Some Band - No Tags.mp3", "wb").write(frame * 160)
open(D + "/Album/Disc 2/broken.mp3", "wb").write(b"this is not a song at all, sorry")
open(D + "/Album/notes.txt", "w").write("not a song")

# A loud two-minute song at 126 beats a minute: calm start, a drop at 15 s, a break at 60 s, a second drop at 75 s
R = 44100; N = R * 120; t = np.arange(N) / R; g = np.random.default_rng(2); beat = 60 / 126; big = ((t > 15) & (t < 60)) | (t > 75); part = np.where(big, 1.0, .25)
since = t % beat; kick = np.sin(2 * np.pi * (45 * since + 9 * (1 - np.exp(-since * 28)))) * np.exp(-since * 9) * big
off = (t + beat / 2) % beat; hats = np.diff(g.normal(0, 1, N + 1)) * np.exp(-off * 45) * part * .25
root = np.array([55.0, 43.65, 65.41, 49.0])[(t / (beat * 4)).astype(int) % 4]; ph = np.cumsum(root) / R; bass = np.tanh(3 * np.sin(2 * np.pi * ph)) * np.clip(since / .12, 0, 1) * part * .5
pad = sum(np.sin(2 * np.pi * ph * k + k) / (1 + abs(k - 8) * .5) for k in (6, 8, 10, 12, 16)) * .16 * (.5 + .5 * part)
y = np.tanh((kick * .9 + hats + bass + pad) * 1.1); y = (np.stack([y, np.roll(y, 40)], 1) * 30000).astype("<i2")
with wave.open(os.path.join(os.path.dirname(os.path.abspath(D)), "loud.wav"), "wb") as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(R); w.writeframes(y.tobytes())
