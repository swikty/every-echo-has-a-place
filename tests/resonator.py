# Checks pitches, directions, decay and rotation of JIResonatorB in the rendered file.
import cmath, math, struct, sys

SR = 48000
raw = open(sys.argv[1], 'rb').read()
i = raw.find(b'data')
n = struct.unpack('<I', raw[i + 4:i + 8])[0]
data = raw[i + 8:i + 8 + n]
vals = struct.unpack('<%df' % (len(data) // 4), data[:len(data) // 4 * 4])
ch = [vals[c::8] for c in range(8)]
ok = True

def comp(sig, f, t0, t1):
    """Complex amplitude of frequency f between t0 and t1 (one row of a DFT)."""
    a, b = int(t0 * SR), int(t1 * SR)
    return sum(sig[k] * cmath.exp(-2j * math.pi * f * k / SR) for k in range(a, b)) * 2 / (b - a)

def azimuth(w, x, y, f, t0, t1):
    cw, cx, cy = comp(w, f, t0, t1), comp(x, f, t0, t1), comp(y, f, t0, t1)
    return math.degrees(math.atan2((cy / cw).real, (cx / cw).real))

def diff(a, b):
    return abs((a - b + 180) % 360 - 180)

bad = sum(1 for v in vals if v != v or abs(v) == float('inf'))
print('NaN / infinities:', bad); ok &= bad == 0
print('Peak of W: %.3f' % max(abs(v) for v in ch[0]))

print('\n1. Pitches and directions (no rotation)')
for f, expected in [(200, 0), (250, 90), (300, 180), (350, -90)]:
    az = azimuth(ch[0], ch[1], ch[2], f, 0.05, 0.45)
    level = abs(comp(ch[0], f, 0.05, 0.45))
    outside = abs(comp(ch[0], f + 25, 0.05, 0.45))      # between two partials: should be low
    good = diff(az, expected) < 2 and level > 5 * outside
    ok &= good
    print('  %3d Hz: azimuth %7.1f (expected %4d) | level %.4f, between partials %.4f  %s'
          % (f, az, expected, level, outside, 'ok' if good else 'WRONG'))

print('\n2. Decay (decay = 1 s -> 60 dB per second)')
a0 = abs(comp(ch[0], 200, 0.10, 0.20)); a1 = abs(comp(ch[0], 200, 0.60, 0.70))
db = 20 * math.log10(a1 / a0)
good = abs(db + 30) < 1.5; ok &= good
print('  falls %.1f dB in 0.5 s (expected -30)  %s' % (db, 'ok' if good else 'WRONG'))

print('\n3. Rotation (0.25 Hz -> 90 degrees per second), 200 Hz partial')
for t, expected in [(1.0, 90), (2.0, 180)]:
    az = azimuth(ch[4], ch[5], ch[6], 200, t - 0.05, t + 0.05)
    good = diff(az, expected) < 3; ok &= good
    print('  t = %.1f s: azimuth %7.1f (expected %4d)  %s' % (t, az, expected, 'ok' if good else 'WRONG'))

print('\n4. Clicks: largest step between samples while rotating: %.5f'
      % max(abs(ch[5][k + 1] - ch[5][k]) for k in range(len(ch[5]) - 1)))

print('RESULT:', 'PASS' if ok else 'FAIL')
sys.exit(0 if ok else 1)
