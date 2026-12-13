// sclang side of the SpinDelayB UGen.
// Output: 4 channels, first-order B-format (W, X, Y, Z), FuMa; same as PanB.

SpinDelayB : MultiOutUGen {
	*ar { |in, base = 0.25, stretch = 1.0, rate = 0.1, spread = 0.785398, elev = 0.0,
		tilt = 0.0, feedback = 0.3, damp = 0.3, numTaps = 4, maxDelay = 4.0|
		^this.multiNew('audio', in, base, stretch, rate, spread, elev,
			tilt, feedback, damp, numTaps, maxDelay)
	}

	init { |... theInputs|
		inputs = theInputs;
		^this.initOutputs(4, rate)
	}

	checkInputs {
		if(inputs.at(0).rate != 'audio') {
			^"SpinDelayB: input 'in' must be audio rate".error
		};
		^this.checkValidInputs
	}
}
