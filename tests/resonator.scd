// NRT test of JIResonatorB. An impulse excites four partials (200, 250, 300, 350 Hz), 90
// degrees apart. Channels 0-3: still. Channels 4-7: rotating at 0.25 Hz.
// Analysis in resonator.py; run with run_tests.sh.

(
var dir = thisProcess.argv[0], def, score, opts;
def = SynthDef(\reso, {
	var imp = Impulse.ar(0);
	var still = JIResonatorB.ar(imp, [1, 5/4, 3/2, 7/4], 200, 1.0, 0, pi / 2, 0, 0, 1);
	var turning = JIResonatorB.ar(imp, [1, 5/4, 3/2, 7/4], 200, 4.0, 0.25, pi / 2, 0, 0, 1);
	Out.ar(0, still ++ turning);
});
score = Score([
	[0.0, [\d_recv, def.asBytes]],
	[0.0, [\s_new, \reso, 1000, 0, 0]],
	[3.0, [\c_set, 0, 0]]
]);
opts = ServerOptions.new.numOutputBusChannels_(8).numInputBusChannels_(0);
score.recordNRT(dir +/+ "resonator.osc", dir +/+ "resonator.wav", sampleRate: 48000,
	headerFormat: "WAV", sampleFormat: "float", options: opts, duration: 3,
	action: { 0.exit });
)
