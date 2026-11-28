#!/usr/bin/env python3
# Checks of the test ROMs:
#   check.py video PPM          the frame of tests/video.s against the palette
#   check.py tone WAV HZ CH     the frequency of channel CH (0 left) of a WAV within 1 %
#   check.py bytes 'DUMP LINE' 'aa bb ..'   the dump of the harness equals the bytes (xx = any)
import sys
def ppm(path):
    d = open(path, 'rb').read()
    parts = d.split(b'\n', 3)
    w, h = map(int, parts[1].split())
    return w, h, parts[3]
def palette():
    return [int(l, 16) for l in open('rtl/vera/palette_ram.mem') if l.strip()]
def video(path):
    w, h, px = ppm(path)
    pal = palette()
    bad = 0
    for y in range(480):
        for x in range(640):
            c = pal[((y // 4) * 320 + (x // 2)) & 255]
            exp = (((c >> 8) & 15) * 17, ((c >> 4) & 15) * 17, (c & 15) * 17)
            i = (y * 640 + x) * 3
            if tuple(px[i:i+3]) != exp:
                if bad < 5: print('  (%d,%d) %s expected %s' % (x, y, tuple(px[i:i+3]), exp))
                bad += 1
    print('video %s: %d bad pixels' % (path, bad))
    return bad == 0
def tone(path, hz, ch='0'):
    import struct, wave
    w = wave.open(path)
    n = w.getnframes(); rate = w.getframerate()
    d = struct.unpack('<%dh' % (n * 2), w.readframes(n))[int(ch)::2]
    d = d[len(d) // 4:]                       # past the start
    mean = sum(d) / len(d)
    ups = [i for i in range(1, len(d)) if d[i - 1] < mean <= d[i]]
    if len(ups) < 3:
        print('tone %s: no tone (%d samples, p-p %d)' % (path, len(d), max(d) - min(d))); return False
    f = (len(ups) - 1) * rate / (ups[-1] - ups[0])
    ok = abs(f - float(hz)) <= float(hz) / 100
    print('tone %s: %.1f Hz (expected %s, p-p %d)' % (path, f, hz, max(d) - min(d)))
    return ok
def bytes_(line, exp):
    got = line.split(':', 1)[1].split()
    e = exp.split()
    ok = len(got) >= len(e) and all(x == 'xx' or x == g for x, g in zip(e, got))
    print('bytes %s (expected %s): %s' % (' '.join(got[:len(e)]), exp, 'ok' if ok else 'FAIL'))
    return ok
if __name__ == '__main__':
    ok = {'video': video, 'tone': tone, 'bytes': bytes_}[sys.argv[1]](*sys.argv[2:])
    sys.exit(0 if ok else 1)
