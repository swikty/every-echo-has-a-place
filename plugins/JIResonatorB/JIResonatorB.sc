// sclang side of the JIResonatorB UGen.
// Output: 4 channels, first-order B-format (W, X, Y, Z), FuMa; same as PanB.
//
// `ratios` is a literal array of just-intonation ratios (up to 24). Together with
// `fund` it is fixed when the synth is created: pitches cannot be swept.

JIResonatorB : MultiOutUGen {
	*ar { |in, ratios = #[1, 2, 3, 4, 5, 6, 7, 8], fund = 98, decay = 2.0, rate = 0.05,
		spread = 2.399963, elev = 0.0, tilt = 0.0, bright = 0.8|
		^this.multiNewList(['audio', in, fund, decay, rate, spread, elev, tilt, bright]
			++ ratios.asArray)
	}

	init { |... theInputs|
		inputs = theInputs;
		^this.initOutputs(4, rate)
	}

	checkInputs {
		if(inputs.at(0).rate != 'audio') {
			^"JIResonatorB: input 'in' must be audio rate".error
		};
		if(inputs.size > 32) {
			^"JIResonatorB: at most 24 ratios".error
		};
		^this.checkValidInputs
	}
}
