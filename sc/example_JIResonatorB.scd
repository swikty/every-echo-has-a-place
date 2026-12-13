// JIResonatorB: listening example in stereo. Build and install the UGens first (see README).

s.options.numInputBusChannels = 0;
s.boot;

(
SynthDef(\resoTest, { |out = 0, decay = 3, rate = 0.05, spread = 2.399963, elev = 0, tilt = 0,
	bright = 0.8, dry = 0.5, amp = 0.5|
	var src, b, w, x, y, z, sig;
	// source: simulated strokes of a prepared guitar, fixed partials
	src = Decay2.ar(Impulse.ar(0.7), 0.002, 0.6)
		* SinOsc.ar([196, 343, 539, 808.5], 0, [0.4, 0.25, 0.2, 0.1]).sum * 0.8;
	// Otonal series on G (98 Hz): harmonics 4 to 15. The pitches are fixed here.
	b = JIResonatorB.ar(src, [4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15] / 4, 98,
		decay, rate, spread, elev, tilt, bright);
	#w, x, y, z = b;
	// dry source in front
	w = w + (src * dry * 0.707); x = x + (src * dry);
	// Stereo decoding by hand: L = W + Y, R = W - Y.
	sig = [(w * 0.7071) + (y * 0.5), (w * 0.7071) - (y * 0.5)];
	sig = HPF.ar(HPF.ar(sig, 44), 59);
	sig = LeakDC.ar(sig);
	sig = Compander.ar(sig, sig, 0.5, 1, 0.5, 0.01, 0.2);
	sig = Limiter.ar(sig * amp, 0.92);
	Out.ar(out, sig);
}).add;
)

x = Synth(\resoTest);
x.set(\decay, 8);   // long resonance
x.set(\rate, 0.2);   // the constellation of partials turns faster
x.set(\spread, pi / 6);   // partials close together
x.set(\spread, 2.399963);   // golden angle: partials all around the listener
x.set(\bright, 0.5);   // darker
x.set(\elev, 0.3, \tilt, 0.08);   // ascending spiral (audible with a 3D decoder)
x.set(\dry, 0);   // only the resonance
x.free;
