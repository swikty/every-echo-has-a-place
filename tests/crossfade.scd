// NRT test: does the pitch move when SpinDelayB changes its delay time?
// A fixed 443 Hz sine, one echo, no rotation, no feedback. At t = 1 s the delay goes
// from 0.25 s to 0.375 s. Analysis in crossfade.py; run with run_tests.sh.

(
var dir = thisProcess.argv[0], def, score, opts;
def = SynthDef(\gliss, { |base = 0.25|
	var b = SpinDelayB.ar(SinOsc.ar(443) * 0.5, base, 1, 0, 0, 0, 0, 0, 0, numTaps: 1, maxDelay: 2);
	Out.ar(0, b);
});
score = Score([
	[0.0, [\d_recv, def.asBytes]],
	[0.0, [\s_new, \gliss, 1000, 0, 0, \base, 0.25]],
	[1.0, [\n_set, 1000, \base, 0.375]],
	[3.5, [\c_set, 0, 0]]
]);
opts = ServerOptions.new.numOutputBusChannels_(4).numInputBusChannels_(0);
score.recordNRT(dir +/+ "crossfade.osc", dir +/+ "crossfade.wav", sampleRate: 48000,
	headerFormat: "WAV", sampleFormat: "float", options: opts, duration: 3.5,
	action: { 0.exit });
)
