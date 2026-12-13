# Analyses the W channel of the rendered file and answers three questions:
#   1. Any NaN?  2. Does the pitch move during the change (glissando)?
#   3. Does the echo really reach the new delay time?
import math, struct, sys

SR, F = 48000, 443.0
raw = open(sys.argv[1], 'rb').read()
i = raw.find(b'data')
n = struct.unpack('<I', raw[i + 4:i + 8])[0]
data = raw[i + 8:i + 8 + n]
vals = struct.unpack('<%df' % (len(data) // 4), data[:len(data) // 4 * 4])
w = vals[0::4]                                   # W channel
ok = True

bad = sum(1 for v in vals if v != v or abs(v) == float('inf'))
print('NaN / infinities:', bad)
ok &= bad == 0

# 2. instantaneous frequency from rising zero crossings, 0.9 s to 2.5 s
crossings = []
for k in range(int(0.9 * SR), int(2.5 * SR)):
    if w[k] <= 0.0 < w[k + 1]:
        crossings.append(k + (-w[k]) / (w[k + 1] - w[k]))   # interpolated position
freqs = [SR / (b - a) for a, b in zip(crossings, crossings[1:])]
dev = max(abs(f - F) for f in freqs) if freqs else float('inf')
print('Largest pitch deviation during the change: %.1f Hz' % dev)
if dev > 20:
    print('  -> GLISSANDO: the pitch moves (should be < 20 Hz)')
    ok = False
else:
    print('  -> no glissando')

# 3. phase of the echo before and after: from 0.25 s to 0.375 s the sine must be
#    delayed by 443 Hz x 0.125 s = 55.375 cycles, that is, 135 degrees.
def phase(t0, t1):
    a, b = int(t0 * SR), int(t1 * SR)
    s = sum(w[k] * math.sin(2 * math.pi * F * k / SR) for k in range(a, b))
    c = sum(w[k] * math.cos(2 * math.pi * F * k / SR) for k in range(a, b))
    return math.degrees(math.atan2(c, s))
delay = (phase(0.5, 0.9) - phase(3.0, 3.4)) % 360
print('Phase delay between the first and last echo: %.1f degrees (expected: 135)' % delay)
if abs(delay - 135) < 5:
    print('  -> the echo has reached the new delay')
else:
    print('  -> THE DELAY HAS NOT CHANGED (or not completely)')
    ok = False

print('RESULT:', 'PASS' if ok else 'FAIL')
sys.exit(0 if ok else 1)
