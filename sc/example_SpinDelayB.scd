// SpinDelayB: listening example in stereo. Build and install the UGens first (see README).

s.options.numInputBusChannels = 0;
s.boot;

(
SynthDef(\spinTest, { |out = 0, base = 0.25, stretch = 1, rate = 0.1, spread = 0.785398,
	elev = 0, tilt = 0, fb = 0.35, damp = 0.3, amp = 0.5|
	var src, b, w, x, y, z, sig;
	// source: short tones at fixed pitches
	src = Decay2.ar(Dust.ar(1.5), 0.005, 0.4) * SinOsc.ar([233.08, 349.23, 466.16]).sum * 0.2;
	b = SpinDelayB.ar(src, base, stretch, rate, spread, elev, tilt, fb, damp, numTaps: 8, maxDelay: 6);
	#w, x, y, z = b;
	// dry source in front
	w = w + (src * 0.707); x = x + src;
	// Stereo decoding by hand: L = W + Y, R = W - Y.
	sig = [(w * 0.7071) + (y * 0.5), (w * 0.7071) - (y * 0.5)];
	sig = HPF.ar(HPF.ar(sig, 44), 59);
	sig = LeakDC.ar(sig);
	sig = Compander.ar(sig, sig, 0.5, 1, 0.5, 0.01, 0.2);
	sig = Limiter.ar(sig * amp, 0.92);
	Out.ar(out, sig);
}).add;
)

x = Synth(\spinTest);
x.set(\rate, 0.25);   // the constellation turns faster
x.set(\spread, pi / 2);   // echoes 90 degrees apart
x.set(\stretch, 1.15);   // geometric spacing of the echoes
x.set(\elev, 0.6, \tilt, -0.15);   // descending spiral (audible with a 3D decoder)
x.set(\fb, 0.6, \damp, 0.6);
x.free;
