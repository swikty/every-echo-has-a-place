// EVERY ECHO HAS A PLACE
// Live performance system for prepared electric guitar and 3D audio effects (prototype).
//
// The system listens to the guitar, records it into two circular memories together with
// its own output, and answers with eighteen kinds of sound event ("layers"). Every event
// is encoded in first-order ambisonics (B-format, FuMa) at its own moving position.
//
//   * FORM: fourteen contrasting blocks (~partes) that advance alone or by hand.
//   * STRATA: nine background layers with independent clocks (29 to 113 s) that ignore
//     the blocks and never line up in the same way twice.
//   * LISTENING: level, brightness, pitch and attacks of the guitar change density,
//     energy, tuning and form.
//   * MONITORING: an approximate binaural decoder for HEADPHONES (not a measured HRTF).
//
// Needs: SuperCollider 3.14, sc3-plugins (NHHall), and the UGens SpinDelayB and
// JIResonatorB from this repository. Variable and layer names are in Spanish; the README
// has a glossary.
//
// Use: evaluate block 1 (settings), then block 2 (everything else). Block 3 has commands
// to play with by hand.

// ---------------------------------------------------------------------------------------
// 1) Settings
// ---------------------------------------------------------------------------------------

(
~conGuitarra = false;   // false = looped recording; true = live input
// Recording that replaces the guitar when there is no live input (first channel only).
// If the file does not exist, a simulated set of five strings is used instead.
~archivoFuente = (thisProcess.nowExecutingPath !? { |p| p.dirname +/+ "guitar.wav" } ? "guitar.wav");
~gananciaArchivo = 3;
~nombreEntrada = "H6";
~canalEntrada = 0;   // first input channel of the interface

// Assumed CC map of the controller; check it against the real device.
~ccFader = (0..7);
~ccKnob = (16..23);
~ccBoton = (32..39);

~raiz = 98;   // G; every pitch is a just ratio of this frequency

// Sections: the character of each one and its possible fundamentals (ratios of ~raiz).
~secciones = (
	negro:        (bases: [1/4, 3/8, 7/16, 1/2], energy: 0.5,  density: 0.55, shade: 0.35, body: 0.45, force: 0.3, morph: 0.45, blur: 0.6),
	insectos:     (bases: [9/8, 3/2, 7/4, 9/4],  energy: 0.82, density: 1.8,  shade: 0.95, body: 0.7, force: 1.1,  morph: 0.75, blur: 0.45),
	corpus:       (bases: [1/2, 3/4, 7/8, 9/8],  energy: 0.78, density: 1.35, shade: 0.72, body: 0.8, force: 0.75, morph: 1.35, blur: 1.2),
	ruptura:      (bases: [1/2, 7/8, 9/8],       energy: 1.0,  density: 2.0,  shade: 0.9,  body: 0.6, force: 1.55, morph: 1.0,  blur: 0.6),
	transparente: (bases: [3/2, 7/4, 9/4, 7/2],  energy: 0.42, density: 0.55, shade: 1.0,  body: 0.4, force: 0.25, morph: 0.45, blur: 0.35),
	masa:         (bases: [3/8, 7/16, 1/2, 3/4], energy: 0.95, density: 1.25, shade: 0.55, body: 1.1, force: 0.85, morph: 1.15, blur: 1.4)
);

// THE PIECE: fourteen blocks. Neighbouring blocks share almost no layers and differ in
// room, register, density and length. Half of the entries are cuts (trans 0.3 s).
// dur: seconds | secciones: sections the form moves between | forma: speed of those changes
// density, energy: multipliers | niv: level of each layer (absent = silent)
// trans: transition time | sala, seco: reverb and direct guitar | congela: freeze the memory
~partes = [
	(nombre: "1. Threshold", dur: 40, secciones: [\transparente], forma: 0.6, density: 0.6, energy: 0.8,
		niv: (halo: 1, acorde: 1, campana: 0.6), trans: 8, sala: 0.7, seco: 0.4),
	(nombre: "2. Points", dur: 22, secciones: [\insectos], forma: 1, density: 0.7, energy: 1,
		niv: (chispa: 1, golpe: 0.8), trans: 0.3, sala: 0.08, seco: 0.6),
	(nombre: "3. Body", dur: 55, secciones: [\negro, \corpus, \masa], forma: 1, density: 1, energy: 1,
		niv: (dron: 1, corpus: 1, campana: 1, morfo: 0.6, grava: 0.6), trans: 6, sala: 0.5, seco: 0.5),
	(nombre: "4. Whistle", dur: 18, secciones: [\transparente], forma: 0.5, density: 0.5, energy: 1.4,
		niv: (silbo: 1, grava: 0.5), trans: 0.3, sala: 0.6, seco: 0),
	(nombre: "5. Swarm", dur: 40, secciones: [\insectos, \corpus], forma: 1.5, density: 1.6, energy: 0.9,
		niv: (insecto: 1, esquirla: 0.8, rafaga: 1, corpus: 0.6), trans: 3, sala: 0.35, seco: 0.4),
	(nombre: "6. Pulse", dur: 32, secciones: [\ruptura, \masa], forma: 1.2, density: 1.2, energy: 1.2,
		niv: (pulso: 1, golpe: 1, muela: 0.7), trans: 0.3, sala: 0.1, seco: 0.5),
	(nombre: "7. Silence", dur: 7, secciones: [\transparente], forma: 1, density: 0.3, energy: 0.5,
		niv: (), trans: 0.2, sala: 0.6, seco: 0, estratos: false),
	(nombre: "8. Mass", dur: 40, secciones: [\masa, \negro], forma: 0.8, density: 1, energy: 1.1,
		niv: (gliss: 1, grava: 1, dron: 0.5), trans: 5, sala: 0.6, seco: 0.2),
	(nombre: "9. Rupture", dur: 28, secciones: [\ruptura, \insectos], forma: 3, density: 2, energy: 1.3,
		niv: (esquirla: 1, rafaga: 1, muela: 0.8, morfo: 0.8, golpe: 0.7, pulso: 0.5), trans: 0.3, sala: 0.3, seco: 0.6),
	(nombre: "10. Chorale", dur: 30, secciones: [\transparente, \corpus], forma: 0.6, density: 0.6, energy: 1,
		niv: (coral: 1, chispa: 0.7), trans: 0.3, sala: 0.5, seco: 0.15, congela: true),
	(nombre: "11. Machine", dur: 45, secciones: [\masa, \negro, \ruptura], forma: 1.2, density: 1.3, energy: 1.1,
		niv: (muela: 1, ecoRed: 1, pulso: 0.8, dron: 0.6, corpus: 0.4), trans: 4, sala: 0.3, seco: 0.5),
	(nombre: "12. Glass", dur: 45, secciones: [\transparente, \corpus], forma: 0.7, density: 0.7, energy: 0.8,
		niv: (morfo: 1, halo: 1, acorde: 1, silbo: 0.7, campana: 0.6), trans: 0.3, sala: 0.7, seco: 0.3, congela: true),
	(nombre: "13. Points II", dur: 18, secciones: [\insectos, \ruptura], forma: 2, density: 1.2, energy: 1,
		niv: (chispa: 1, golpe: 0.6, insecto: 0.4, rafaga: 0.5), trans: 0.3, sala: 0.1, seco: 0.5),
	(nombre: "14. Remains", dur: 60, secciones: [\negro, \transparente], forma: 0.5, density: 0.4, energy: 0.6,
		niv: (dron: 0.6, acorde: 0.7, grava: 0.7, ecoRed: 0.5, coral: 0.5), trans: 10, sala: 0.7, seco: 0.3, congela: true)
];
)

(
// ---------------------------------------------------------------------------------------
// 2) Everything else
// ---------------------------------------------------------------------------------------
if(~conGuitarra) {
	s.options.inDevice = ~nombreEntrada;
	s.options.numInputBusChannels = 2;
} {
	s.options.numInputBusChannels = 0;
};
s.options.memSize = 65536 * 8;
s.options.numWireBufs = 256;
s.options.hardwareBufferSize = 256;   // less latency for playing

s.waitForBoot {
	var caos, elige, fijo, gira, vivo, irreg, desaf, flujo, polvo, sucio, aire, brilla, distor, deriva, grano;

	// caos: a value between 0 and 1 that wanders without repeating (Lorenz attractor).
	caos = { |f = 4| (A2K.kr(LorenzL.ar(f, h: 0.02, xi: Rand(-0.3, 0.3), yi: Rand(-0.2, 0.2)))
		* 0.5 + 0.5).clip(0, 1) };
	// elige: on each trigger, picks a value from a list and holds it.
	elige = { |trig, lista, c, k = 1|
		Select.kr(Latch.kr((c * k).frac, trig) * (lista.size - 0.01), lista) };
	// fijo: picks a value from a list when the synth is created and keeps it.
	fijo = { |lista| Select.kr(Rand(0, lista.size - 0.01), lista) };
	// gira: B-format encoder. Each sound draws its way of moving when it is born (rotation,
	// pendulum, random walk or still), changes elevation slowly, and comes closer or goes
	// away (`lejos`): a distant sound is softer and darker.
	gira = { |sig, azi, vel, elev = 0|
		var modo = Rand(0, 3.999), az, el, lejos;
		az = azi + Select.kr(modo, [
			LFSaw.kr(vel, Rand(0, 2)).range(-pi, pi),
			LFTri.kr((vel.abs * 2) + 0.01, Rand(0, 4)) * Rand(0.4, 1.5),
			LFNoise2.kr((vel.abs * 4) + 0.03) * pi,
			DC.kr(0)]);
		el = (elev + (LFNoise2.kr(Rand(0.03, 0.15)) * 0.5)).clip(-1.2, 1.4);
		lejos = LFNoise2.kr(Rand(0.03, 0.12)).range(0, 1);
		PanB.ar(LPF.ar(sig, lejos.linexp(0, 1, 17000, 3500)) * lejos.linlin(0, 1, 1.3, 0.5), az, el) };

	// vivo: slow and fast micro-variation of amplitude.
	vivo = { |c, k = 1|
		Lag.kr((c * k).frac, 3).linlin(0, 1, 0.5, 1) * Lag.kr((c * k * 7.7).frac, 0.12).linlin(0, 1, 0.9, 1)
			* LFNoise2.kr(Rand(0.1, 0.45)).range(0.72, 1) };
	// irreg: triggers without a fixed period.
	irreg = { |rate, c, k = 1| Impulse.kr(rate * Lag.kr((c * k).frac, 0.2).linexp(0, 1, 0.4, 2.4)) };
	// desaf: detuning of a few cents, fixed for the life of the event.
	desaf = { |cents = 10| (Rand(cents.neg, cents) * 0.01).midiratio };
	// flujo: long overlapping grains of the memory; a sustained sound made of guitar.
	flujo = { |buf, c, rate = 1, gd = 2, zona = 0.5, k = 1|
		GrainBuf.ar(1, irreg.(2.5 / gd, c, k), gd, sndbuf: buf, rate: rate,
			pos: (zona + ((c * k * 3.1).frac * 0.08)).wrap(0, 1), interp: 4) };
	// polvo: very short, dense, irregular grains. Broadband excitation made of guitar.
	polvo = { |buf, c, dens = 120|
		var t = Impulse.kr(dens * Lag.kr((c * 3.3).frac, 0.1).linexp(0, 1, 0.5, 2));
		GrainBuf.ar(1, t, (c * 311).frac.linexp(0, 1, 0.008, 0.03), sndbuf: buf,
			rate: Select.kr((c * 631).frac * 5.99, [1, 1.5, 2, 3, 4, 6]),
			pos: (c * 977).frac, interp: 4) * 4 };
	// aire: the same idea read very high and high-pass filtered; the breath of the sound.
	aire = { |buf, c, dens = 150|
		var t = Impulse.kr(dens * Lag.kr((c * 4.7).frac, 0.1).linexp(0, 1, 0.5, 2));
		HPF.ar(GrainBuf.ar(1, t, (c * 271).frac.linexp(0, 1, 0.004, 0.02), sndbuf: buf,
			rate: Select.kr((c * 557).frac * 5.99, [4, 6, 8, 10, 12, 16]),
			pos: (c * 883).frac, interp: 4), 2500) * 6 };
	// brilla: exciter. Saturates only the upper range and adds the new harmonics.
	brilla = { |sig, g = 4|
		sig + (HPF.ar(((HPF.ar(sig, 900) * g) + (HPF.ar(sig, 900).squared * g)).tanh, 2200) * 0.5) };
	// sucio: asymmetric saturation, like a valve.
	sucio = { |sig, d = 2| ((sig * d) + (sig.squared * 0.3 * d)).tanh / d.sqrt };
	// distor: three-band distortion. Each band saturates separately, so the low end does not
	// mask the highs. pre = drive, mez = dry/wet; the output level hardly changes with drive.
	distor = { |sig, pre = 12, mez = 0.5|
		var lo, hi, mid, wet;
		lo = LPF.ar(sig, 350); hi = HPF.ar(sig, 2200); mid = sig - lo - hi;
		wet = ((lo * pre * 0.6) + ((lo * pre * 0.6).squared * 0.3)).tanh
			+ ((mid * pre) + ((mid * pre).squared * 0.4)).tanh
			+ ((hi * pre * 1.5).tanh * 0.6);
		wet = LPF.ar(LeakDC.ar(wet), 8500) / (pre * 0.5);
		XFade2.ar(sig, wet, (mez * 2 - 1).clip(-1, 1)) };
	// deriva: slow random drift of pitch around its place (in cents). Not a vibrato.
	deriva = { |cents = 10, vel = 0.07|
		(LFNoise2.kr(vel * Rand(0.6, 1.5)) * cents * 0.01).midiratio };
	// grano: noise that follows the envelope of the sound; if the sound stops, so does the noise.
	grano = { |sig, cant = 0.5, corte = 1500|
		sig + (HPF.ar(PinkNoise.ar, corte) * Amplitude.ar(sig, 0.004, 0.12) * cant) };

	// --- source, listening and memory ---
	// simul: 0 = live input, 1 = simulated strings, 2 = looped recording.
	// `ampli` adds an amplifier stage: pre-emphasis, asymmetric saturation and loudspeaker.
	SynthDef(\guitIn, { |out = 0, canal = 0, simul = 0, gain = 1, buf = 0, gFile = 0.7, ampli = 0.35|
		var in, sim, sig, frase, rafaga, arch, pre, amp;
		in = SoundIn.ar(canal);
		frase = LFPulse.ar(1 / 31, 0, 0.62);
		rafaga = CombL.ar(LPF.ar(Decay2.ar(Impulse.ar(5.5) * LFPulse.ar(1 / 47, 0.4, 0.12),
			0.0005, 0.006), 3000), 0.05, 1 / 294, 1.2) * 0.5;
		sim = [73.5, 98, 147, 171.5, 220.5].collect { |f, i|
			var trig = Impulse.ar(1 / [2.3, 3.1, 4.7, 5.3, 7.9][i], [0, 0.35, 0.6, 0.15, 0.8][i]) * frase;
			var exc = LPF.ar(Decay2.ar(trig, 0.0005, 0.006), 2600);
			var cuerda = CombL.ar(exc, 0.05, 1 / f, [5, 4.5, 4, 3, 2.5][i]);
			var objeto = Ringz.ar(exc, f * [2.76, 3.4, 5.4, 4.1, 6.3][i], 0.5) * 0.05;
			LPF.ar(cuerda, 3200) + objeto
		}.sum + rafaga * 1.8;
		arch = PlayBuf.ar(1, buf, BufRateScale.kr(buf), loop: 1);
		arch = Compander.ar(arch, arch, 0.08, 1, 0.4, 0.005, 0.25) * gFile;
		sig = Select.ar(simul, [in, sim, arch]);
		sig = HPF.ar(LeakDC.ar(sig), 59) * Lag.kr(gain, 0.05);
		pre = sig + (HPF.ar(sig, 700) * 3) + (HPF.ar(sig, 2200) * 3);
		amp = ((pre * 2.2) + (pre.squared * 0.6)).tanh * 0.55;
		amp = LPF.ar(BPeakEQ.ar(amp, 2800, 1, 3), 6500);
		sig = XFade2.ar(sig, amp, Lag.kr(ampli, 0.1).linlin(0, 1, -1, 1));
		Out.ar(out, sig);
	}).add;

	// Listening: level, brightness, pitch and attacks of the guitar, sent to the language by OSC.
	SynthDef(\escucha, { |in = 0|
		var sig, lo, mid, hi, tot, brillo, rms, ataque, freq, hay;
		sig = In.ar(in, 1);
		lo = Amplitude.kr(LPF.ar(sig, 400), 0.05, 0.2);
		mid = Amplitude.kr(BPF.ar(sig, 1500, 1.0), 0.05, 0.2);
		hi = Amplitude.kr(HPF.ar(sig, 4000), 0.05, 0.2);
		tot = lo + mid + hi + 1e-5;
		brillo = Lag.kr((hi + (mid * 0.5)) / tot, 0.3);
		rms = Lag.kr(Amplitude.kr(sig, 0.05, 0.2), 0.3);
		ataque = Onsets.kr(FFT(LocalBuf(512), sig), 0.5);
		#freq, hay = Pitch.kr(sig, 110, 60, 1200, ampThreshold: 0.02, median: 7);
		SendReply.kr(Impulse.kr(8), '/guit', [rms, brillo, freq, hay]);
		SendReply.kr(ataque, '/ataque', [rms]);
	}).add;

	// Memory: records guitar + feedback from the system. recLevel + preLevel = 1.
	SynthDef(\recMem, { |in = 0, fb = 0, buf = 0, pre = 0.67, vuelta = 0.5|
		var sig, p;
		p = Lag.kr(pre, 0.3).clip(0, 1);
		sig = In.ar(in, 1) + (In.ar(fb, 1) * vuelta);
		sig = LPF.ar(HPF.ar(LeakDC.ar(sig), 35), 11500);
		sig = Limiter.ar(sig, 0.65);
		RecordBuf.ar(sig, buf, recLevel: 1 - p, preLevel: p, loop: 1);
	}).add;

	// --- layers ---
	// Common arguments: bf = B-format bus, rv = reverb send, fb = memory send, niv = layer level.
	//
	// Dron: eight long readings of the same zone of the memory, slightly detuned, each with its
	// own position, over a JIResonatorB that resonates with them.
	SynthDef(\dron, { |bf = 0, rv = 0, fb = 0, niv = 0, buf = 0, fund = 55, amp = 0.05,
		dur = 40, shade = 0.7, body = 0.8, inest = 0.7, azi = 0, vel = 0.02, elev = 0|
		var ratios, env, c, zona, corte, voces, mono, tono, nivel, soplo;
		ratios = \ratios.ir(0 ! 12);
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env([0, 1, 0.85, 0], [dur * 0.3, dur * 0.4, dur * 0.3], [3, 0, -3]),
			doneAction: 2);
		c = caos.(Rand(2.0, 5.0));
		zona = Rand(0.05, 0.95);
		corte = shade.linexp(0, 1, 4500, 14000);
		voces = 8.collect { |i|
			var r = [1, 1, 1, 2, 0.5, 3, 4, 1.5][i] * desaf.(14) * deriva.(9, 0.05);
			var v = flujo.(buf, c, r, Rand(1.5, 4.0), zona + Rand(-0.03, 0.03), i + 1.3)
				* vivo.(c, i + 2.1) * [1, 1, 1, 0.8, 0.9, 0.6, 0.5, 0.7][i];
			LPF.ar(brilla.(distor.(v, 8 + (inest * 10), inest.linlin(0, 1, 0.15, 0.55)), 3), corte) * env * amp * nivel * 0.5
		};
		soplo = (aire.(buf, c, Rand(100.0, 200.0)) + (HPF.ar(PinkNoise.ar, 1800) * LFNoise2.kr(0.13).range(0, 0.7)))
			* vivo.(c, 9.3) * env * amp * nivel * 0.05;
		mono = voces.sum;
		tono = JIResonatorB.ar(mono, ratios, fund, Rand(2.0, 6.0), vel, 2.399963, elev, 0.03,
			shade.linlin(0, 1, 0.5, 0.9)) * body * 0.25;
		Out.ar(bf, tono + gira.(soplo, azi + pi, vel * -0.4, elev.abs + 0.3) + voces.collect { |v, i|
			gira.(v, azi + (i * 0.25pi), vel * [1, -1][i % 2] * Rand(0.5, 1.5), elev * [1, -0.6][i % 2])
		}.sum);
		Out.ar(rv, mono * 0.3);
		Out.ar(fb, mono * 0.2);
	}).add;

	// Corpus: irregular grains of the memory at just ratios, through formants and resonators.
	SynthDef(\corpus, { |bf = 0, rv = 0, fb = 0, niv = 0, buf = 0, fund = 98, amp = 0.045,
		dur = 12, dens = 14, rate = 1, morph = 1, blur = 0.7, azi = 0, elev = 0|
		var env, c, trig, salto, g, form, reson, smear, sig, az, nivel;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env([0, 1, 0.72, 0], [dur * 0.24, dur * 0.5, dur * 0.26], [4, -1, -5]),
			doneAction: 2);
		c = caos.(Rand(4.0, 9.0));
		trig = irreg.(dens.clip(3, 55), c, 1.7);
		g = GrainBuf.ar(1, trig, elige.(trig, [0.14, 0.22, 0.35, 0.5, 0.75, 1.1], c, 3.1), sndbuf: buf,
			rate: rate * desaf.(9) * (TRand.kr(-14, 14, trig) * 0.01).midiratio * elige.(trig, [0.5, 3/4, 1, 9/8, 4/3, 3/2, 2, 3, 4], c, 5.9),
			pos: Latch.kr((c * 9.7).frac, trig), interp: 4,
			mul: Latch.kr((c * 41).frac, trig).linlin(0, 1, 0.25, 1));
		form = Formlet.ar(g, elige.(trig, [300, 450, 700, 1100, 1700, 2600, 3900, 5700], c, 7.3),
			0.004, elige.(trig, [0.06, 0.1, 0.18, 0.28], c, 2.3)) * 0.12;
		reson = Ringz.ar(HPF.ar(g, 90) * 0.08,
			fund * desaf.(12) * elige.(trig, [3/4, 1, 3/2, 2, 3, 4, 6, 9], c, 11.9),
			elige.(trig, [0.25, 0.6, 1.3, 2.8], c, 4.7));
		smear = (AllpassC.ar(g, 0.14, fijo.([0.027, 0.041, 0.067, 0.097]), 1.4) * (0.18 * blur))
			+ (CombC.ar(g, 0.2, fijo.([0.023, 0.037, 0.061, 0.089, 0.131]), 1.8) * (0.14 * blur));
		sig = brilla.(distor.(grano.(g * 0.45, 0.35) + smear + (form * morph) + (reson * 0.25), 10, 0.3), 4);
		sig = LPF.ar(HPF.ar(LeakDC.ar(sig), 50), 14000);
		sig = Compander.ar(sig, sig, 0.24, 1, 0.38, 0.006, 0.11);
		sig = Limiter.ar(sig * env * amp, 0.7) * nivel;
		salto = irreg.(2.5, c, 6.3);
		az = azi + Lag.kr(Latch.kr((c * 13.3).frac, salto), 0.04).linlin(0, 1, -pi, pi);
		Out.ar(bf, PanB.ar(sig, az, elev));
		Out.ar(rv, sig * 0.18);
		Out.ar(fb, sig * 0.22);
	}).add;

	// Esquirla (splinter): fragile scraping gesture that speeds up or slows down, through the
	// modes of a metal plate, thrown into space by SpinDelayB.
	SynthDef(\esquirla, { |bf = 0, rv = 0, fb = 0, niv = 0, buf = 0, fund = 220, amp = 0.065,
		dur = 3.5, force = 1, base = 0.07, stretch = 1.2, azi = 0, vel = 0.8, elev = 0|
		var env, c, tasa, trig, exc, placa, form, sig, nivel, b;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env([0, 1, 0.45, 0], [dur * 0.06, dur * 0.5, dur * 0.44], [8, -2, -8]));
		Line.kr(0, 1, dur + 2.5, doneAction: 2);
		c = caos.(Rand(8.0, 16.0));
		tasa = XLine.kr(Rand(4.0, 30.0) * force.max(0.3), Rand(4.0, 60.0) * force.max(0.3), dur);
		trig = irreg.(tasa, c, 2.3);
		exc = GrainBuf.ar(1, trig, Latch.kr((c * 311).frac, trig).linexp(0, 1, 0.006, 0.06),
			sndbuf: buf, rate: elige.(trig, [2, 3, 4, 6, 8, 12], c, 5.1),
			pos: Latch.kr((c * 7.9).frac, trig), interp: 4,
			mul: Latch.kr((c * 3.3).frac, trig).linlin(0, 1, 0.3, 1)) * 3;
		exc = grano.(exc, 0.9, 3000);
		placa = [1, 2.76, 5.4, 8.93, 13.34].collect { |m, i|
			Ringz.ar(exc, (fund * m * desaf.(30) * XLine.kr(1, Rand(0.93, 1.05), dur)).clip(60, 14000), Rand(0.05, 0.6) / (i + 1)) * (0.5 / (i + 1))
		}.sum * 0.2;
		form = Formlet.ar(exc, (fund * elige.(trig, [2.1, 3.2, 4.7, 6.8], c, 11.7)).clip(60, 12000),
			0.002, 0.1) * 0.3;
		sig = brilla.(distor.((exc * 0.6) + placa + form, 6 + (force * 8), 0.6), 4);
		sig = LPF.ar(HPF.ar(LeakDC.ar(sig), 75), 15000);
		sig = Compander.ar(sig, sig, 0.2, 1, 0.34, 0.004, 0.08);
		sig = Limiter.ar(sig * env * amp, 0.7) * nivel;
		b = SpinDelayB.ar(sig, base, stretch, vel, 1.256637, elev, 0.1, 0.35, 0.3,
			numTaps: 5, maxDelay: 1.5);
		Out.ar(bf, (b * 0.8) + PanB.ar(sig * 0.6, azi, elev));
		Out.ar(rv, sig * 0.14);
		Out.ar(fb, sig * 0.18);
	}).add;

	// Morfo: spectral cross between the live guitar and its memory.
	SynthDef(\morfo, { |bf = 0, rv = 0, fb = 0, niv = 0, in = 0, buf = 0, amp = 0.28, dur = 24,
		rate = 1, corte = 4600, azi = 0, vel = 0.01, elev = 0|
		var env, c, a, b, cA, cB, cA2, cB2, cB3, x1, x2, m, resto, sig, nivel;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env([0, 1, 1, 0], [dur * 0.25, dur * 0.4, dur * 0.35], \sin), doneAction: 2);
		c = caos.(Rand(1.0, 2.5));
		a = In.ar(in, 1);
		b = PlayBuf.ar(1, buf, rate * desaf.(8) * BufRateScale.kr(buf), 1, Rand(0, 1) * BufFrames.kr(buf), 1);
		cA = FFT(LocalBuf(4096), a);
		cB = FFT(LocalBuf(4096), b);
		cA2 = PV_Copy(cA, LocalBuf(4096));
		cB2 = PV_Copy(cB, LocalBuf(4096));
		cB3 = PV_Copy(cB, LocalBuf(4096));
		x1 = PV_CopyPhase(cA, cB);
		x2 = PV_MagMul(cA2, cB2);
		m = PV_BinWipe(x1, x2, Lag.kr(c, 4).linlin(0, 1, -0.95, 0.95));
		m = PV_MagSmear(m, 5);
		m = PV_MagFreeze(m, (c * 5.3).frac > 0.72);
		resto = IFFT(PV_MagSmear(cB3, 9)) * 0.12;
		sig = IFFT(m);
		sig = sig + IFFT(PV_BinShift(FFT(LocalBuf(4096), sig), 2))
			+ (IFFT(PV_BinShift(FFT(LocalBuf(4096), sig), 3)) * 0.8);
		sig = brilla.(sig + resto, 4) * vivo.(c, 3.7);
		sig = LPF.ar(HPF.ar(sig, 55), corte);
		sig = Limiter.ar(sig * amp, 0.6) * env * nivel;
		Out.ar(bf, gira.(sig, azi, vel, elev));
		Out.ar(rv, sig * 0.3);
		Out.ar(fb, sig * 0.15);
	}).add;

	// Halo: six very narrow filters on stretched partials, excited by guitar grains.
	SynthDef(\halo, { |bf = 0, rv = 0, niv = 0, buf = 0, freq = 392, amp = 0.04, atk = 14,
		sus = 30, rel = 20, azi = 0, vel = 0.01, elev = 0.3|
		var st, env, c, exc, sig, nivel;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		st = Rand(1.001, 1.012);
		env = EnvGen.kr(Env([0, 1, 1, 0], [atk, sus, rel], [2, 0, -3]), doneAction: 2);
		c = caos.(Rand(2.0, 5.0));
		exc = polvo.(buf, c, Rand(90.0, 160.0)) + (flujo.(buf, c, 2, 1.5, Rand(0.0, 1.0), 1.9) * 0.5)
			+ (aire.(buf, c, Rand(120.0, 200.0)) * 0.2)
			+ (PinkNoise.ar * LFNoise2.kr(0.17).range(0.02, 0.14));
		sig = [1, 2, 3, 5, 7, 9].collect { |r, i|
			var f = (freq * r.pow(st) * desaf.(6) * deriva.(5, 0.1)).clip(40, 13000);
			var bloom = EnvGen.kr(Env([0, 1], [atk * (0.7 + (i * 0.28)) * Rand(0.85, 1.3)], \sin));
			var p = Resonz.ar(exc, f, 0.003) * (r ** -0.6) * bloom * vivo.(c, i + 1.7);
			gira.(p * env * amp * nivel, azi + (i * 2.399963), vel * [1, -1][i % 2], elev)
		}.sum;
		Out.ar(bf, sig);
		Out.ar(rv, sig[0] * 0.6);
	}).add;

	// Acorde: seven inharmonic pitches, each breathing separately in its own place.
	SynthDef(\acorde, { |bf = 0, rv = 0, niv = 0, buf = 0, base = 160, amp = 0.035, dur = 40,
		atk = 12, rel = 18, azi = 0, vel = 0.005, elev = 0.2|
		var env, c, exc, sig, nivel;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env.linen(atk, (dur - atk - rel).max(0.1), rel, 1, \sin), doneAction: 2);
		c = caos.(Rand(1.5, 4.0));
		exc = polvo.(buf, c, Rand(70.0, 130.0)) + flujo.(buf, c, 1, 2.5, Rand(0.0, 1.0), 2.7)
			+ aire.(buf, c, Rand(100.0, 180.0))
			+ (PinkNoise.ar * LFNoise2.kr(0.11).range(0.02, 0.1));
		sig = [1, 1.126, 1.203, 1.414, 1.498, 1.887, 2.013].collect { |r, i|
			var p = (Resonz.ar(exc, base * r, 0.004) + (Resonz.ar(exc, base * r * 0.5, 0.006) * 0.3)
					+ (Resonz.ar(exc, (base * r * 3).clip(40, 13000), 0.003) * 0.5))
				* vivo.(c, i + 4.3) / 7;
			gira.(p * env * amp * nivel, azi + (i * 2pi / 7), vel, elev)
		}.sum;
		Out.ar(bf, sig);
		Out.ar(rv, sig[0] * 0.8);
	}).add;

	// Campana (bell): stretched partials in JIResonatorB, excited by the live guitar.
	SynthDef(\campana, { |bf = 0, rv = 0, fb = 0, niv = 0, in = 0, buf = 0, fund = 110,
		amp = 0.05, dur = 16, decay = 4, vel = 0.01, elev = 0|
		var ratios, env, c, b, nivel;
		ratios = \ratios.ir(0 ! 12);
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env([0, 1, 1, 0], [dur * 0.2, dur * 0.5, dur * 0.3], \sin), doneAction: 2);
		c = caos.(Rand(3.0, 6.0));
		b = JIResonatorB.ar(In.ar(in, 1) + (polvo.(buf, c, 60) * 0.15) + (aire.(buf, c, 90) * 0.3), ratios,
			fund * desaf.(10), decay, vel, 2.399963, elev, 0.05, 0.92) * env * amp * nivel;
		Out.ar(bf, b);
		Out.ar(rv, b[0] * 0.5);
		Out.ar(fb, b[0] * 0.3);
	}).add;

	// Muela (grinder): guitar and memory saturated and multiplied by a delayed copy of
	// themselves (ring modulation without an oscillator), then a moving filter.
	SynthDef(\muela, { |bf = 0, rv = 0, fb = 0, niv = 0, in = 0, buf = 0, freq = 55,
		drive = 2.2, amp = 0.045, dur = 10, azi = 0, vel = 0.01, elev = 0|
		var env, c, git, grave, rm, sig, nivel;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env([0, 1, 1, 0], [dur * 0.3, dur * 0.4, dur * 0.3], \sin), doneAction: 2);
		c = caos.(Rand(1.5, 3.0));
		git = In.ar(in, 1);
		grave = flujo.(buf, c, 0.5 * desaf.(10), 1.2, Rand(0.0, 1.0), 1.3)
			+ flujo.(buf, c, 0.75 * desaf.(10), 0.9, Rand(0.0, 1.0), 2.9);
		sig = sucio.((grave * 2) + (git * 3), drive * 3);
		rm = sig * DelayC.ar(sig, 0.05, ((1 / (freq * 1.7503)) * deriva.(80, 0.2)).clip(0.0005, 0.05)) * 2;
		sig = XFade2.ar(sig, rm, Lag.kr(c, 3).linlin(0, 1, -0.7, 0.7));
		sig = distor.(sig, 4 + (drive * 4), 0.75);
		sig = RLPF.ar(sig, (freq * Lag.kr((c * 3.7).frac, 1.5).linexp(0, 1, 3, 40)).clip(120, 6500), 0.35);
		sig = LPF.ar(LeakDC.ar(brilla.(sig, 3)), 8000) * env * amp * nivel;
		Out.ar(bf, gira.(sig, azi, vel, elev));
		Out.ar(rv, sig * 0.2);
		Out.ar(fb, sig * 0.3);
	}).add;

	// EcoRed: feedback network of five tuned echoes, excited by the guitar.
	SynthDef(\ecoRed, { |bf = 0, rv = 0, fb = 0, niv = 0, in = 0, root = 98, fbk = 0.85,
		amp = 0.5, dur = 25, azi = 0, vel = 0.015, elev = 0|
		var env, ent, cols, vuelta, mono, nivel;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env([0, 1, 1, 0], [5, (dur - 19).max(1), 14], \sin));
		Line.kr(0, 1, dur + 6, doneAction: 2);
		ent = (In.ar(in, 1) * env) + LocalIn.ar(1);
		cols = [0.089, 0.151, 0.233, 0.377, 0.487].collect { |t, i|
			BPF.ar(DelayN.ar(ent, 0.5, t), (root * [2, 5, 9, 13, 21][i] * desaf.(8)).clip(55, 7000), 0.08) * 3.5
		};
		vuelta = LeakDC.ar(cols.sum * fbk / 5);
		vuelta = AllpassC.ar(vuelta, 0.043, 0.043, 1.2);
		vuelta = sucio.(vuelta, 1.4) * 0.9;
		vuelta = LPF.ar(HPF.ar(vuelta, 55), 9000);
		LocalOut.ar(vuelta);
		mono = cols.sum / 5 * amp * nivel;
		Out.ar(bf, cols.collect { |col, i|
			gira.(col * amp * nivel / 5, azi + (i * 0.4pi), vel * [1, -0.6, 1.3, -1, 0.8][i], elev)
		}.sum);
		Out.ar(rv, mono * 0.25);
		Out.ar(fb, mono * 0.2);
	}).add;

	// Insecto: two narrow high filters on guitar grains that arrive in irregular bursts.
	SynthDef(\insecto, { |bf = 0, rv = 0, niv = 0, buf = 0, freq = 2200, amp = 0.07, dur = 6,
		azi = 0, vel = 0.05, elev = 0.3|
		var env, c, golpes, exc, sig, nivel;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env([0, 1, 0.85, 0], [dur * 0.4, dur * 0.3, dur * 0.3], \sin), doneAction: 2);
		c = caos.(Rand(6.0, 12.0));
		golpes = Decay2.kr(irreg.(Rand(5.0, 11.0), c, 2.9), 0.01, 0.14).clip(0, 1);
		exc = polvo.(buf, c, Rand(60.0, 120.0)) * (0.25 + golpes);
		exc = exc + (aire.(buf, c, 140) * (0.25 + golpes)) + (WhiteNoise.ar * 0.06 * golpes);
		sig = Resonz.ar(exc, freq.clip(150, 7000) * desaf.(15) * deriva.(45, 0.9), 0.002)
			+ (Resonz.ar(exc, (freq * 1.494).clip(150, 10500), 0.003) * 0.5);
		sig = sig * env * amp * nivel;
		Out.ar(bf, gira.(sig, azi, vel, elev));
		Out.ar(rv, sig * 0.3);
	}).add;

	// Golpe (hit): a struck object. A fragment of memory excites five membrane modes. Dry.
	SynthDef(\golpe, { |bf = 0, rv = 0, niv = 0, buf = 0, freq = 90, amp = 0.3, dec = 0.35,
		duro = 0.5, dur = 1.5, azi = 0, elev = 0|
		var nivel, exc, cuerpo, sig;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		exc = PlayBuf.ar(1, buf, BufRateScale.kr(buf) * Rand(0.5, 2.0), 1, Rand(0, 0.95) * BufFrames.kr(buf))
			* EnvGen.ar(Env.perc(0.001, 0.03)) * 8;
		exc = exc + (WhiteNoise.ar * EnvGen.ar(Env.perc(0.0005, 0.008)) * duro.clip(0, 2) * 0.5);
		cuerpo = [1, 1.59, 2.14, 2.65, 3.6].collect { |m, i|
			Ringz.ar(exc, (freq * m).clip(30, 9000), dec / (i + 1)) / (i + 1)
		}.sum * 0.12;
		sig = (cuerpo + (exc * 0.4)).tanh * amp * nivel;
		Line.kr(0, 1, dur, doneAction: 2);
		Out.ar(bf, PanB.ar(sig, azi, elev));
		Out.ar(rv, sig * 0.06);
	}).add;

	// Pulso: a fixed fragment repeated at an exact rate; every repetition jumps to another
	// direction (golden angle).
	SynthDef(\pulso, { |bf = 0, rv = 0, fb = 0, niv = 0, buf = 0, tasa = 8, amp = 0.25, dur = 8,
		rate = 1, ancho = 0.35, azi = 0, elev = 0|
		var nivel, env, trig, g, sig;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env.linen(0.005, dur, 0.02), doneAction: 2);
		trig = Impulse.kr(tasa);
		g = GrainBuf.ar(1, trig, ancho / tasa, sndbuf: buf, rate: rate, pos: Rand(0, 0.9), interp: 4);
		sig = HPF.ar(distor.((g * 10).tanh, 6, 0.4), 70) * env * amp * nivel;
		Out.ar(bf, PanB.ar(sig, azi + (PulseCount.kr(trig) * 2.399963), elev));
		Out.ar(rv, sig * 0.05);
		Out.ar(fb, sig * 0.2);
	}).add;

	// Gliss: a mass of six lines that rise or fall together, each at its own speed.
	SynthDef(\gliss, { |bf = 0, rv = 0, fb = 0, niv = 0, buf = 0, amp = 0.2, dur = 18,
		desde = 1, hasta = 2, azi = 0, vel = 0.02, elev = 0|
		var nivel, env, c, voces;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env([0, 1, 1, 0], [dur * 0.3, dur * 0.5, dur * 0.2], \sin), doneAction: 2);
		c = caos.(Rand(2.0, 4.0));
		voces = 6.collect { |i|
			var r = XLine.kr(desde * Rand(0.8, 1.25), hasta * Rand(0.8, 1.25), dur * Rand(0.7, 1.0));
			var v = GrainBuf.ar(1, Impulse.kr(Rand(9.0, 16.0)), 0.22, sndbuf: buf, rate: r,
				pos: Rand(0.0, 0.9), interp: 4);
			(v * 6).tanh * vivo.(c, i + 1.9) * env * amp * nivel
		};
		Out.ar(bf, voces.collect { |v, i| gira.(v, azi + (i * pi / 3), vel * [1, -1][i % 2], elev) }.sum);
		Out.ar(rv, voces.sum * 0.25);
		Out.ar(fb, voces.sum * 0.15);
	}).add;

	// Silbo (whistle): feedback. The guitar enters a tuned comb filter that almost self-oscillates.
	SynthDef(\silbo, { |bf = 0, rv = 0, niv = 0, in = 0, buf = 0, freq = 784, amp = 0.12, dur = 14,
		azi = 0, vel = 0.01, elev = 0.4|
		var nivel, env, c, exc, f, sig;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env([0, 1, 1, 0], [dur * 0.4, dur * 0.4, dur * 0.2], [4, 0, -4]), doneAction: 2);
		c = caos.(Rand(1.0, 3.0));
		f = (freq * deriva.(7, 0.15)).clip(200, 6000);
		exc = In.ar(in, 1) + (flujo.(buf, c, 1, 1.5, Rand(0.0, 1.0), 1.1) * 0.6);
		sig = CombL.ar(BPF.ar(exc, f, 0.2), 0.02, 1 / f, 14);
		sig = (BPF.ar(sig, f, 0.03) * 12).tanh;
		sig = (sig + (BPF.ar(sig, (f * 2).clip(200, 12000), 0.05) * 0.5)) * vivo.(c, 2.3) * env * amp * nivel;
		Out.ar(bf, gira.(sig, azi, vel, elev));
		Out.ar(rv, sig * 0.5);
	}).add;

	// Grava (gravel): low noise floor through four slowly drifting resonances.
	SynthDef(\grava, { |bf = 0, rv = 0, niv = 0, freq = 49, amp = 0.3, dur = 30, azi = 0,
		vel = 0.01, elev = 0|
		var nivel, env, n, sig;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env([0, 1, 1, 0], [dur * 0.35, dur * 0.3, dur * 0.35], \sin), doneAction: 2);
		n = BrownNoise.ar;
		sig = [1, 1.5, 2.02, 2.74].collect { |m|
			Resonz.ar(n, (freq * m * deriva.(25, 0.05)).clip(25, 400), 0.03)
				* LFNoise2.kr(Rand(0.05, 0.2)).range(0.15, 1)
		}.sum * 6;
		sig = LPF.ar((sig + (LPF.ar(n, 110) * 0.15)).tanh, 450) * env * amp * nivel;
		Out.ar(bf, gira.(sig, azi, vel, elev) + [sig * 0.5, 0, 0, 0]);
		Out.ar(rv, sig * 0.15);
	}).add;

	// Chispa (spark): isolated points, each with its own pitch, length and direction. Dry.
	SynthDef(\chispa, { |bf = 0, rv = 0, niv = 0, dens = 6, freq = 3000, amp = 0.25, dur = 10,
		elev = 0|
		var nivel, env, t, sig;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env.linen(0.01, dur, 0.3), doneAction: 2);
		t = Dust.kr(dens);
		sig = Ringz.ar(T2A.ar(t) * TRand.kr(0.2, 1, t),
			TExpRand.kr(freq * 0.4, (freq * 2.5).min(15000), t), TExpRand.kr(0.003, 0.07, t));
		sig = sig.tanh * env * amp * nivel;
		Out.ar(bf, PanB.ar(sig, TRand.kr(-pi, pi, t), TRand.kr(-0.4, 1.0, t)));
		Out.ar(rv, sig * 0.04);
	}).add;

	// Coral: motionless block. Reads the memory for 0.3 s and freezes its spectrum.
	SynthDef(\coral, { |bf = 0, rv = 0, niv = 0, buf = 0, amp = 0.35, dur = 8, rate = 1,
		azi = 0, elev = 0.2|
		var nivel, env, hiela, sig;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env.linen(0.04, dur, 0.06), doneAction: 2);
		hiela = EnvGen.kr(Env([0, 0, 1], [0.3, 0]));
		sig = 2.collect { |i|
			var src = PlayBuf.ar(1, buf, rate * [1, 1.5][i] * BufRateScale.kr(buf), 1,
				Rand(0, 0.9) * BufFrames.kr(buf), 1);
			(IFFT(PV_MagFreeze(FFT(LocalBuf(8192), src), hiela)) * 8).tanh
		};
		sig = sig * env * amp * nivel * (hiela.lag(0.05));
		Out.ar(bf, PanB.ar(sig[0], azi, elev) + PanB.ar(sig[1], azi + pi, elev));
		Out.ar(rv, sig.sum * 0.2);
	}).add;

	// Rafaga (burst): very short stochastic cloud of memory fragments.
	SynthDef(\rafaga, { |bf = 0, rv = 0, fb = 0, niv = 0, buf = 0, dens = 60, amp = 0.4, dur = 1.2,
		lo = 0.5, hi = 4|
		var nivel, env, t, g, sig;
		nivel = Lag.kr(In.kr(niv, 1), 0.3);
		env = EnvGen.kr(Env.linen(0.004, dur, 0.03), doneAction: 2);
		t = Dust.kr(XLine.kr(dens * Rand(0.3, 1.0), dens * Rand(0.5, 2.0), dur));
		g = GrainBuf.ar(1, t, TExpRand.kr(0.005, 0.05, t), sndbuf: buf, rate: TExpRand.kr(lo, hi, t),
			pos: TRand.kr(0, 0.95, t), interp: 4, mul: TRand.kr(0.2, 1, t));
		sig = (g * 8).tanh * env * amp * nivel;
		Out.ar(bf, PanB.ar(sig, TRand.kr(-pi, pi, t), TRand.kr(-0.3, 0.9, t)));
		Out.ar(rv, sig * 0.08);
		Out.ar(fb, sig * 0.15);
	}).add;

	// --- master ---
	// Dry guitar in front + B-format + reverb, then the binaural approximation and the output
	// chain: HPF 44 -> HPF 59 -> LeakDC -> Compander -> Limiter 0.92.
	SynthDef(\masterB, { |inDry = 0, inB = 0, inRv = 0, out = 0, dry = 0.5, sala = 0.5, amp = 0.65|
		var d, w, x, y, z, rv, hall, sig, nSala, izq, der;
		d = In.ar(inDry, 1) * Lag.kr(dry, 0.3);
		#w, x, y, z = In.ar(inB, 4);
		w = w + (d * 0.707); x = x + d;
		nSala = Lag.kr(sala, 1.2);
		rv = In.ar(inRv, 1) + (d * 0.2);
		hall = NHHall.ar([rv, DelayN.ar(rv, 0.05, 0.019)], 5.5, 0.7, 200, 0.7, 5000, 0.6, 0.6, 0.6, 0.2, 0);
		w = w + ((hall[0] + hall[1]) * 0.5 * nSala);
		y = y + ((hall[0] - hall[1]) * 0.7 * nSala);
		x = x + (DelayN.ar(hall[1] - hall[0], 0.05, 0.031) * 0.5 * nSala);
		// HEADPHONES: six virtual loudspeakers (four in a square, one above, one below). Each one
		// reads the B-format like a directional microphone pointing at it and reaches both ears;
		// at the far ear it arrives later (up to 0.65 ms), softer and darker (head shadow).
		izq = 0; der = 0;
		[[0.25pi, 0, 1], [-0.25pi, 0, 1], [0.75pi, 0, 1], [-0.75pi, 0, 1], [0, 0.5pi, 0.35], [0, -0.33pi, 0.35]].do { |a|
			var az = a[0], el = a[1], peso = a[2], lat = sin(az) * cos(el), alt, cerca, lejano;
			alt = ((w * 0.55) + (0.6 * ((x * cos(az) * cos(el)) + (y * lat) + (z * sin(el))))) * peso;
			if(az.abs > 0.5pi) { alt = BHiShelf.ar(alt, 4000, 1, -6) };
			if(el > 0.3) { alt = BPeakEQ.ar(alt, 7500, 1, 5) };
			if(el < -0.3) { alt = LPF.ar(alt, 4500) };
			cerca = alt;
			lejano = if(lat.abs > 0.01) {
				LPF.ar(DelayN.ar(alt, 0.001, 0.00065 * lat.abs), 16000 - (11000 * lat.abs)) * (1 - (0.88 * lat.abs))
			} { alt };
			if(lat >= 0) { izq = izq + cerca; der = der + lejano } { der = der + cerca; izq = izq + lejano };
		};
		sig = [izq, der] * 0.38;
		sig = HPF.ar(HPF.ar(sig, 44), 59);
		sig = LeakDC.ar(sig);
		sig = BHiShelf.ar(sig, 3500, 1, 1) * 0.5;
		sig = Compander.ar(sig, sig, 0.3, 1, 0.34, 0.004, 0.1);
		sig = Limiter.ar(sig * Lag.kr(amp, 0.1), 0.92);
		Out.ar(out, sig);
	}).add;

	s.sync;

	~nombres = [\dron, \corpus, \esquirla, \morfo, \halo, \acorde, \campana, \muela, \ecoRed, \insecto,
		\golpe, \pulso, \gliss, \silbo, \grava, \chispa, \coral, \rafaga];
	~idx = { |capa| ~nombres.indexOf(capa) };

	// State. ~mano = controller, ~parteMul = what the block asks for, ~oido = what is being played.
	~st = (seccion: \transparente, base: ~raiz * 3 / 2).putAll(~secciones[\transparente]);
	~mano = (density: 1, energy: 1, shade: 1, blur: 1, force: 1, giro: 1, forma: 1);
	~parteMul = (density: 1, energy: 1, forma: 1);
	~oido = (toque: 0.6, brillo: 0.4, ultimoAtaque: 0, ataques: List.new, ultimaBase: 0);
	~auto = true;   // sections change on their own
	~avanza = true;   // blocks advance on their own
	~sigueNota = true;   // the fundamental follows the played pitch
	~parte = 0;
	~nivObj = 0 ! 18;   // target level of each layer
	~nivAct = 0 ! 18;   // current level
	~grupo = 1 ! 18;   // what the faders ask for
	~trans = 8;
	// STRATA: each one is on for a fraction `ciclo` of its `periodo` (seconds). The periods
	// are prime numbers, so their coincidences do not repeat during the piece.
	~estratos = [
		(capa: \golpe,   periodo: 29,  ciclo: 0.3,  fase: 0.5,  niv: 0.5),
		(capa: \rafaga,  periodo: 37,  ciclo: 0.25, fase: 0.8,  niv: 0.5),
		(capa: \chispa,  periodo: 41,  ciclo: 0.4,  fase: 0.1,  niv: 0.45),
		(capa: \insecto, periodo: 53,  ciclo: 0.35, fase: 0.6,  niv: 0.35),
		(capa: \corpus,  periodo: 59,  ciclo: 0.4,  fase: 0.3,  niv: 0.4),
		(capa: \grava,   periodo: 67,  ciclo: 0.5,  fase: 0.9,  niv: 0.5),
		(capa: \silbo,   periodo: 83,  ciclo: 0.3,  fase: 0.45, niv: 0.35),
		(capa: \halo,    periodo: 97,  ciclo: 0.5,  fase: 0.7,  niv: 0.4),
		(capa: \ecoRed,  periodo: 113, ciclo: 0.4,  fase: 0.2,  niv: 0.35)
	];
	~fundidoEstr = 6;
	~conEstratos = true;
	~relojTotal = 0;
	~estrObj = 0 ! 18;
	~estrAct = 0 ! 18;
	~densGlobal = 1.4;   // multiplies the density of everything

	~seccion = { |nombre|
		var sec = ~secciones[nombre];
		~st.putAll(sec);
		~st[\seccion] = nombre;
		~st[\base] = ~raiz * sec[\bases].choose;
	};
	~energia = { ~st[\energy] * ~mano[\energy] * ~parteMul[\energy] * (0.35 + (0.65 * ~oido[\toque])) };
	~densidad = { (~st[\density] * ~mano[\density] * ~parteMul[\density] * ~densGlobal
		* (0.5 + (0.5 * ~oido[\toque]))).max(0.1) };
	// Shade: section x controller x brightness of the guitar.
	~sombra = { (~st[\shade] * ~mano[\shade] * (0.6 + (0.8 * ~oido[\brillo]))).clip(0, 1) };
	~dir = { (azi: rrand(-pi, pi), elev: rrand(-0.5, 0.9)) };

	// Enter a block: sets the target level of each layer and the values the block asks for.
	~irAParte = { |i|
		var p;
		~parte = i.clip(0, ~partes.size - 1);
		p = ~partes[~parte];
		~nivObj = ~nombres.collect { |c| p[\niv][c] ? 0 };
		~trans = p[\trans] ? 8;
		~parteMul = (density: p[\density] ? 1, energy: p[\energy] ? 1, forma: p[\forma] ? 1);
		~conEstratos = p[\estratos] ? true;
		~seccion.(p[\secciones].choose);
		p
	};
	// One step of the transition towards the target levels. Returns what goes to the level bus.
	~pasoNivel = { |dt|
		~nivAct = ~nivAct.collect { |v, i|
			var d = ~nivObj[i] - v, paso = dt / ~trans.max(0.1);
			if(d.abs <= paso) { ~nivObj[i] } { v + (d.sign * paso) }
		};
		~relojTotal = ~relojTotal + dt;
		~estrObj = 0 ! 18;
		if(~conEstratos) {
			~estratos.do { |e|
				if(((~relojTotal / e[\periodo]) + e[\fase]).frac < e[\ciclo]) {
					~estrObj[~idx.(e[\capa])] = e[\niv] } };
		};
		~estrAct = ~estrAct.collect { |v, i|
			var d = ~estrObj[i] - v, paso = dt / ~fundidoEstr;
			if(d.abs <= paso) { ~estrObj[i] } { v + (d.sign * paso) }
		};
		max(~nivAct, ~estrAct) * ~grupo
	};
	// Should this layer produce events now?
	~activa = { |capa| max(~nivObj[~idx.(capa)], ~estrObj[~idx.(capa)]) > 0.02 };

	// The guitar tunes the system: the played pitch goes to the nearest just ratio, in register.
	~afina = { |freq|
		var justas = [1, 9/8, 7/6, 5/4, 4/3, 11/8, 3/2, 13/8, 7/4, 2];
		var r = freq / ~raiz, q, base, lim;
		r = r * (2 ** r.log2.floor.neg);
		q = justas[(justas.log2 - r.log2).abs.minIndex];
		lim = ~secciones[~st[\seccion]][\bases];
		base = ~raiz * q;
		while { base > (~raiz * lim.maxItem * 1.2) } { base = base / 2 };
		while { base < (~raiz * lim.minItem * 0.8) } { base = base * 2 };
		~st[\base] = base;
	};

	// One event of a layer: returns [SynthDef name, arguments].
	~suceso = { |capa, mas|
		var d = ~dir.(), comun, n = ~b.niv.index + ~idx.(capa), g = ~mano[\giro], e;
		comun = [\bf, ~b.bf, \rv, ~b.rv, \fb, ~b.fb, \niv, n, \azi, d.azi, \elev, d.elev];
		e = switch(capa,
			\dron, { comun ++ [\buf, [~b.bufA, ~b.bufB].choose,
				\fund, ~st[\base] * [0.5, 1, 1.5, 2, 3].choose,
				\amp, rrand(0.018, 0.07) * ~kDron * ~energia.(), \dur, rrand(25.0, 60.0),
				\shade, ~sombra.(), \body, ~st[\body], \inest, ~densidad.() * 0.45,
				\vel, rrand(0.01, 0.06) * [1, -1].choose * g,
				\ratios, ([1] ++ [0.5, 33/32, 16/15, 9/8, 7/6, 6/5, 5/4, 11/8, 4/3, 7/5, 3/2, 13/8,
					7/4, 2, 3].scramble.keep(rrand(5, 11))).extend(12, 0)] },
			\corpus, { comun ++ [\buf, [~b.bufA, ~b.bufB].choose, \fund, ~st[\base],
				\amp, rrand(0.016, 0.06) * ~kCorpus * ~energia.(), \dur, exprand(3.0, 16.0),
				\dens, exprand(5, 38) * ~densidad.(),
				\rate, [0.5, 2/3, 3/4, 1, 9/8, 4/3, 3/2].choose,
				\morph, ~st[\morph], \blur, ~st[\blur] * ~mano[\blur]] },
			\esquirla, { comun ++ [\buf, [~b.bufA, ~b.bufB].choose,
				\fund, ~st[\base] * [2, 3, 4, 5, 6, 8].choose,
				\amp, rrand(0.016, 0.07) * ~kEsquirla * ~energia.(), \dur, exprand(0.4, 5.0),
				\force, ~st[\force] * ~mano[\force],
				\base, [0.031, 0.047, 0.073, 0.113, 0.167].choose, \stretch, rrand(1.05, 1.5),
				\vel, rrand(0.3, 1.6) * [1, -1].choose * g] },
			\morfo, { comun ++ [\in, ~b.dry, \buf, ~b.bufA,
				\amp, rrand(0.15, 0.3) * 3.5 * ~energia.(), \dur, rrand(14.0, 30.0),
				\rate, [0.5, 1, 1, 3/2].choose, \corte, ~sombra.().linexp(0, 1, 1800, 9000),
				\vel, rrand(0.005, 0.03) * [1, -1].choose * g] },
			\halo, { comun ++ [\buf, ~b.bufA, \elev, rrand(0.2, 1.0), \freq, ~st[\base] * [3, 4, 6, 8, 12].choose,
				\amp, rrand(0.02, 0.05) * ~kHalo * ~energia.(), \atk, rrand(8.0, 16.0),
				\sus, rrand(15.0, 40.0), \rel, rrand(12.0, 24.0), \vel, rrand(0.004, 0.02) * g] },
			\acorde, { comun ++ [\buf, ~b.bufA, \base, ~st[\base] * [2, 3, 4, 6].choose,
				\amp, rrand(0.025, 0.045) * ~kAcorde * ~energia.(), \dur, rrand(28.0, 55.0),
				\atk, rrand(8.0, 14.0), \rel, rrand(14.0, 22.0), \vel, rrand(0.003, 0.012) * g] },
			\campana, { comun ++ [\in, ~b.dry, \buf, ~b.bufA, \fund, ~st[\base] * [2, 3, 4, 6].choose,
				\amp, rrand(0.03, 0.07) * ~kCampana * ~energia.(), \dur, rrand(10.0, 24.0),
				\decay, exprand(2.0, 9.0), \vel, rrand(0.005, 0.04) * [1, -1].choose * g,
				\ratios, ((1..9) ** rrand(1.03, 1.11)).extend(12, 0)] },
			\muela, { comun ++ [\in, ~b.dry, \buf, ~b.bufA, \freq, ~st[\base] * [0.5, 1, 1].choose,
				\drive, rrand(1.6, 3.2) * ~mano[\force],
				\amp, rrand(0.03, 0.06) * ~kMuela * ~energia.(), \dur, rrand(6.0, 16.0),
				\vel, rrand(0.004, 0.02) * [1, -1].choose * g] },
			\ecoRed, { comun ++ [\in, ~b.dry, \root, ~st[\base], \fbk, rrand(0.7, 0.9),
				\amp, rrand(0.35, 0.6) * ~kEcoRed * ~energia.(), \dur, rrand(22.0, 36.0),
				\vel, rrand(0.008, 0.03) * g] },
			\insecto, { comun ++ [\buf, [~b.bufA, ~b.bufB].choose, \elev, rrand(-0.2, 1.1), \freq, ~st[\base] * [12, 16, 18, 21, 24, 28, 32, 36, 42].choose,
				\amp, rrand(0.03, 0.08) * ~kInsecto * ~energia.(), \dur, rrand(3.0, 9.0),
				\vel, rrand(0.02, 0.2) * [1, -1].choose * g] },
			\golpe, { comun ++ [\buf, [~b.bufA, ~b.bufB].choose,
				\freq, ~st[\base] * [0.5, 1, 1.5, 2, 3].choose,
				\amp, rrand(0.5, 1.0) * ~kGolpe * ~energia.(), \dec, exprand(0.08, 0.9),
				\duro, ~st[\force] * ~mano[\force], \dur, 2] },
			\pulso, { comun ++ [\buf, [~b.bufA, ~b.bufB].choose, \tasa, [4, 5, 6, 7.5, 9, 12].choose,
				\amp, rrand(0.6, 1.0) * ~kPulso * ~energia.(), \dur, rrand(4.0, 12.0),
				\rate, [0.5, 1, 1, 2, 3].choose, \ancho, [0.15, 0.3, 0.5, 0.8].choose] },
			\gliss, { var par = [[0.5, 2], [2, 0.5], [1, 4], [4, 1], [0.25, 1], [1, 0.25]].choose;
				comun ++ [\buf, [~b.bufA, ~b.bufB].choose,
				\amp, rrand(0.6, 1.0) * ~kGliss * ~energia.(), \dur, rrand(12.0, 26.0),
				\desde, par[0], \hasta, par[1], \vel, rrand(0.01, 0.05) * [1, -1].choose * g] },
			\silbo, { comun ++ [\in, ~b.dry, \buf, ~b.bufA, \elev, rrand(0.2, 1.0),
				\freq, ~st[\base] * [4, 6, 8, 12, 16].choose,
				\amp, rrand(0.6, 1.0) * ~kSilbo * ~energia.(), \dur, rrand(8.0, 18.0),
				\vel, rrand(0.004, 0.02) * g] },
			\grava, { comun ++ [\freq, (~st[\base] * [0.5, 1].choose).clip(35, 110),
				\amp, rrand(0.6, 1.0) * ~kGrava * ~energia.(), \dur, rrand(20.0, 40.0),
				\vel, rrand(0.004, 0.02) * g] },
			\chispa, { comun ++ [\dens, exprand(1.5, 14) * ~densidad.(), \freq, exprand(1200, 7000),
				\amp, rrand(0.5, 1.0) * ~kChispa * ~energia.(), \dur, rrand(6.0, 14.0)] },
			\coral, { comun ++ [\buf, [~b.bufA, ~b.bufB].choose, \rate, [0.5, 1, 1.5, 2].choose,
				\amp, rrand(0.6, 1.0) * ~kCoral * ~energia.(), \dur, exprand(3.0, 12.0)] },
			\rafaga, { var lo = [0.25, 0.5, 1, 2].choose;
				comun ++ [\buf, [~b.bufA, ~b.bufB].choose, \dens, exprand(25, 120) * ~densidad.(),
				\amp, rrand(0.5, 1.0) * ~kRafaga * ~energia.(), \dur, exprand(0.25, 2.5),
				\lo, lo, \hi, lo * [2, 4, 8].choose] }
		);
		[capa, e ++ (mas ? [])]
	};
	// Calibration gains, measured layer by layer in rendered audio.
	~kDron = 300; ~kCorpus = 130; ~kEsquirla = 300; ~kHalo = 1400;
	~kAcorde = 3000; ~kCampana = 11; ~kMuela = 12; ~kEcoRed = 18; ~kInsecto = 260;
	~kGolpe = 4.5; ~kPulso = 3; ~kGliss = 2; ~kSilbo = 1.6; ~kGrava = 1.4;
	~kChispa = 7; ~kCoral = 2.4; ~kRafaga = 5.4;

	// Waiting time until the next event of each layer (seconds). Short events use an exponential law.
	~expo = { |media| (1.0.rand.max(1e-4).log.neg * media).clip(media * 0.05, media * 4) };
	~espera = { |capa|
		switch(capa,
			\forma, { rrand(4.0, 9.0) / (~mano[\forma] * ~parteMul[\forma]) },
			\dron, { rrand(7.0, 16.0) / ~densidad.() },
			\corpus, { ~expo.(1.4) / ~densidad.() },
			\esquirla, { ~expo.(1.6) / ~densidad.() },
			\morfo, { rrand(9.0, 18.0) },
			\halo, { rrand(10.0, 22.0) },
			\acorde, { rrand(14.0, 28.0) },
			\campana, { ~expo.(8.0) / ~densidad.().sqrt },
			\muela, { ~expo.(7.0) / ~densidad.().sqrt },
			\ecoRed, { rrand(16.0, 28.0) },
			\insecto, { ~expo.(0.8) / ~densidad.() },
			\golpe, { ~expo.(3.0) / ~densidad.() },
			\pulso, { rrand(5.0, 12.0) },
			\gliss, { rrand(9.0, 18.0) },
			\silbo, { rrand(6.0, 14.0) },
			\grava, { rrand(12.0, 24.0) },
			\chispa, { rrand(5.0, 11.0) },
			\coral, { rrand(4.0, 13.0) },
			\rafaga, { ~expo.(2.2) / ~densidad.() }
		)
	};

	// The WAY each layer appears: a list of [delay, arguments]. How many events are born, when
	// and with what. This is where the behaviour lives.
	~gesto = { |capa|
		switch(capa,
			\dron, { Array.fill([1, 2].choose, { |j| [j * rrand(0.2, 0.9), nil] }) },
			\esquirla, { if(0.55.coin or: { ~st[\seccion] == \ruptura }) {
				Array.fill([1, 2, 3, 5].choose, { |j| [j * rrand(0.04, 0.28), nil] }) } { [] } },
			\insecto, { Array.fill([1, 2, 3].choose, { |j| [j * rrand(0.05, 0.4), nil] }) },
			// a phrase in one place with one body, accelerating or slowing down
			\golpe, { var n = [1, 2, 3, 5, 8, 13].choose, iv = exprand(0.07, 0.5),
				q = [0.82, 0.9, 1, 1, 1.12, 1.25].choose, tt = 0, d = ~dir.(),
				f = ~st[\base] * [0.5, 1, 1.5, 2, 3].choose, dec = exprand(0.08, 0.9);
				Array.fill(n, { |j| var r = [tt, [\azi, d.azi, \elev, d.elev, \freq, f, \dec, dec]];
					tt = tt + iv; iv = (iv * q).clip(0.03, 1.5); r }) },
			// sometimes two machines at once in a 3:2, 4:3 or 5:4 ratio
			\pulso, { var tasa = [4, 5, 6, 7.5, 9, 12].choose, dur = rrand(4.0, 12.0);
				if(0.4.coin) { [[0, [\tasa, tasa, \dur, dur]],
					[0, [\tasa, tasa * [3/2, 4/3, 5/4].choose, \dur, dur]]] }
				{ [[0, [\tasa, tasa, \dur, dur]]] } },
			\rafaga, { var tt = 0; Array.fill([1, 1, 2, 3].choose, { |j| var r = [tt, nil];
				tt = tt + exprand(0.3, 2.0); r }) },
			{ [[0, nil]] }
		)
	};

	// Voice limit: maximum number of simultaneous events per layer. If it is full, no event is born.
	~maxVoces = (dron: 4, corpus: 8, esquirla: 8, morfo: 2, halo: 4, acorde: 3, campana: 4,
		muela: 3, ecoRed: 2, insecto: 11, golpe: 20, pulso: 3, gliss: 3, silbo: 3, grava: 2,
		chispa: 5, coral: 2, rafaga: 5);
	~fines = ();
	~nombres.do { |c| ~fines[c] = List.new };
	~cabe = { |capa, ahora|
		~fines[capa] = ~fines[capa].select { |fin| fin > ahora }.asList;
		~fines[capa].size < ~maxVoces[capa]
	};
	~apunta = { |capa, ahora, args|
		var ev = (), d;
		args.pairsDo { |k, v| ev[k] = v };
		d = if(capa == \halo) { ev[\atk] + ev[\sus] + ev[\rel] } { (ev[\dur] ? 10) * 1.15 };
		~fines[capa].add(ahora + d);
	};

	// Buses, memory and groups. Order: source -> events -> memory -> master.
	~b = (
		dry: Bus.audio(s, 1), bf: Bus.audio(s, 4), rv: Bus.audio(s, 1), fb: Bus.audio(s, 1),
		niv: Bus.control(s, 18),
		bufA: Buffer.alloc(s, (s.sampleRate * 12).asInteger, 1),
		bufB: Buffer.alloc(s, (s.sampleRate * 5).asInteger, 1)
	);
	~bufFuente = if(File.exists(~archivoFuente)) { Buffer.readChannel(s, ~archivoFuente, channels: [0]) };
	if(~bufFuente.isNil) { "No recording found: using the simulated strings.".postln };
	~b.niv.setn(0 ! 18);
	~gFuente = Group.head(s);
	~gFx = Group.after(~gFuente);
	~gMem = Group.after(~gFx);
	~gMaster = Group.after(~gMem);
	s.sync;

	~fuente = Synth(\guitIn, [\out, ~b.dry, \canal, ~canalEntrada,
		\simul, if(~conGuitarra) { 0 } { if(~bufFuente.notNil) { 2 } { 1 } },
		\buf, ~bufFuente ? 0, \gFile, ~gananciaArchivo], ~gFuente);
	~escucha = Synth.tail(~gFuente, \escucha, [\in, ~b.dry]);
	~memA = Synth(\recMem, [\in, ~b.dry, \fb, ~b.fb, \buf, ~b.bufA, \pre, 0.67], ~gMem);
	~memB = Synth(\recMem, [\in, ~b.dry, \fb, ~b.fb, \buf, ~b.bufB, \pre, 0.4], ~gMem);
	~master = Synth(\masterB, [\inDry, ~b.dry, \inB, ~b.bf, \inRv, ~b.rv], ~gMaster);

	~cpuMax = 60;   // % CPU above which nothing new is born
	// Launch an event only if the layer has room and the CPU load allows it.
	~lanza = { |capa, mas|
		var ahora = Main.elapsedTime, e;
		if(~cabe.(capa, ahora) and: { s.avgCPU < ~cpuMax }) {
			e = ~suceso.(capa, mas);
			~apunta.(capa, ahora, e[1]);
			Synth(e[0], e[1], ~gFx);
		};
	};

	// Play the gesture of a layer.
	~toca = { |capa|
		~gesto.(capa).do { |gs| SystemClock.sched(gs[0], { ~lanza.(capa, gs[1]); nil }) };
	};

	~congelada = false;
	~congelar = { |si|
		~congelada = si ? ~congelada.not;
		~memA.set(\pre, if(~congelada) { 1 } { 0.67 });
		~memB.set(\pre, if(~congelada) { 1 } { 0.4 });
		if(~congelada) { "Memory frozen".postln } { "Memory recording".postln };
	};

	~relojParte = 0;
	// Change block (by hand or by the clock of the piece).
	~ir = { |i|
		var p = ~irAParte.(i);
		~relojParte = 0;
		~congelar.(p[\congela] ? false);
		~master.set(\sala, p[\sala] ? 0.5, \dry, p[\seco] ? 0.5);
		p[\niv].keysDo { |capa| ~toca.(capa) };
		("=== " ++ p[\nombre] ++ " ===  (" ++ p[\dur] ++ " s)").postln;
	};
	~siguiente = { if(~parte < (~partes.size - 1)) { ~ir.(~parte + 1) } { ~final.() } };
	~anterior = { ~ir.(~parte - 1) };
	// Ending: every layer fades to zero in 20 s and nothing new is born.
	~final = { ~nivObj = 0 ! 18; ~trans = 20; ~avanza = false; ~conEstratos = false; ~fundidoEstr = 20; "=== Ending ===".postln };

	// --- listening ---
	OSCdef(\guit, { |msg|
		var rms = msg[3], x = (rms * 12).clip(0, 1), ahora = Main.elapsedTime;
		~oido[\toque] = if(x > ~oido[\toque]) { x } { (~oido[\toque] * 0.985) + (x * 0.015) };
		if(rms > 0.01) { ~oido[\brillo] = (~oido[\brillo] * 0.9) + (msg[4].clip(0, 1) * 0.1) };
		if(~sigueNota and: { msg[6] > 0.9 } and: { rms > 0.02 }
			and: { (ahora - ~oido[\ultimaBase]) > 3 }) {
			~oido[\ultimaBase] = ahora;
			~afina.(msg[5]);
		};
	}, '/guit');

	// An isolated attack gets a chord and a bell; normal attacks get splinters; many attacks
	// in a row make the form jump to the section `ruptura`.
	OSCdef(\ataque, { |msg|
		var ahora = Main.elapsedTime, silencio = ahora - ~oido[\ultimoAtaque];
		var fuerza = (msg[3] * 10).clip(0.3, 2);
		if(silencio > 0.25) {
			~oido[\ultimoAtaque] = ahora;
			~oido[\ataques].add(ahora);
			~oido[\ataques] = ~oido[\ataques].select { |t| (ahora - t) < 2 }.asList;
			if(silencio > 4) {
				if(~activa.(\acorde) or: { ~activa.(\halo) }) { ~lanza.(\acorde, [\atk, 3]) };
				~lanza.(\campana);
			} {
				if(~activa.(\esquirla)) {
					rrand(1, 3).do { ~lanza.(\esquirla, [\force, ~st[\force] * ~mano[\force] * fuerza]) };
				};
			};
			if(~auto and: { ~oido[\ataques].size >= 6 }) { ~seccion.(\ruptura) };
		};
	}, '/ataque');

	// --- routines: levels and clock, form, and one routine per layer ---
	~rNivel = Routine({
		loop {
			~b.niv.setn(~pasoNivel.(0.1));
			~relojParte = ~relojParte + 0.1;
			if(~avanza and: { ~relojParte >= ~partes[~parte][\dur] }) { ~siguiente.() };
			0.1.wait;
		}
	}).play;

	~rForma = Routine({
		loop {
			~espera.(\forma).wait;
			if(~auto) {
				~seccion.(~partes[~parte][\secciones].choose);
				("-> " ++ ~st[\seccion] ++ "  (" ++ ~st[\base].round(0.01) ++ " Hz)").postln;
			};
		}
	}).play;

	~capas = ~nombres.collect { |capa|
		Routine({
			rrand(0.2, 2.0).wait;
			loop {
				if(~activa.(capa)) { ~toca.(capa) };
				~espera.(capa).wait;
			}
		}).play;
	};

	~ir.(0);

	// --- controller ---
	// Fader 1: guitar input            Knob 1: density
	// Fader 2: body layers             Knob 2: energy
	// Fader 3: grain layers            Knob 3: shade (dark .. bright)
	// Fader 4: gesture layers          Knob 4: blur
	// Fader 5: harmony layers          Knob 5: force
	// Fader 6: echo network            Knob 6: rotation
	// Fader 7: reverb                  Knob 7: speed of the form
	// Fader 8: master volume           Knob 8: dry guitar
	// S1 previous block | S2 next block | S3 automatic advance | S4 automatic sections
	// S5 freeze memory | S6 launch a chord | S7 burst of splinters | S8 ending
	~familias = [[\dron, \campana, \muela, \grava, \gliss, \coral], [\corpus, \morfo, \rafaga],
		[\esquirla, \insecto, \golpe, \chispa, \pulso], [\halo, \acorde, \silbo], [\ecoRed]];
	MIDIClient.init;
	MIDIIn.connectAll;
	MIDIdef.cc(\nano, { |val, num|
		var v = val / 127, i;
		case
		{ num == ~ccFader[0] } { ~fuente.set(\gain, v * 2) }
		{ (i = ~ccFader[1..5].indexOf(num)).notNil } {
			~familias[i].do { |c| ~grupo[~idx.(c)] = v * 2 } }
		{ num == ~ccFader[6] } { ~master.set(\sala, v) }
		{ num == ~ccFader[7] } { ~master.set(\amp, v) }
		{ num == ~ccKnob[0] } { ~mano[\density] = v.linexp(0, 1, 0.25, 3) }
		{ num == ~ccKnob[1] } { ~mano[\energy] = v.linexp(0, 1, 0.2, 2) }
		{ num == ~ccKnob[2] } { ~mano[\shade] = v.linlin(0, 1, 0.2, 1.6) }
		{ num == ~ccKnob[3] } { ~mano[\blur] = v * 2 }
		{ num == ~ccKnob[4] } { ~mano[\force] = v.linexp(0, 1, 0.2, 2) }
		{ num == ~ccKnob[5] } { ~mano[\giro] = v.linexp(0, 1, 0.1, 6) }
		{ num == ~ccKnob[6] } { ~mano[\forma] = v.linexp(0, 1, 0.2, 4) }
		{ num == ~ccKnob[7] } { ~master.set(\dry, v) }
		{ ~ccBoton.includes(num) and: { val > 0 } } {
			switch(~ccBoton.indexOf(num),
				0, { ~anterior.() },
				1, { ~siguiente.() },
				2, { ~avanza = ~avanza.not; ("Automatic advance: " ++ ~avanza).postln },
				3, { ~auto = ~auto.not; ("Automatic sections: " ++ ~auto).postln },
				4, { ~congelar.() },
				5, { ~lanza.(\acorde, [\atk, 3]) },
				6, { 5.do { ~lanza.(\esquirla) } },
				7, { ~final.() }
			);
		};
	});
	"Ready. Without a controller, see section 3.".postln;
};
)

// ---------------------------------------------------------------------------------------
// 3) By hand
// ---------------------------------------------------------------------------------------
~siguiente.();
~anterior.();
~ir.(3);   // go to a block (0 = block 1 .. 13 = block 14)
~avanza = false;
~avanza = true;
~final.();

~nivObj = ~nombres.collect { |c| if(c == \muela) { 1 } { 0 } };   // hear one layer alone
~nivObj = ~nombres.collect { |c| if(c == \ecoRed) { 1 } { 0 } };
~nivObj = ~nombres.collect { |c| if(c == \acorde) { 1 } { 0 } };
~nivObj = ~nombres.collect { |c| if(c == \campana) { 1 } { 0 } };
~nivObj = ~nombres.collect { |c| if(c == \insecto) { 1 } { 0 } };
~ir.(~parte);   // back to the mix of the block

~lanza.(\acorde, [\atk, 3]);
5.do { ~lanza.(\esquirla) };
~mano[\density] = 2;
~mano[\energy] = 1.5;
~sigueNota = false;   // stop the guitar from tuning the system
~congelar.();
~master.set(\dry, 0);
~master.set(\sala, 0.8);

// Calibrate the input: play loudly for 5 s and watch `level`. It should stay between
// 0.5 and 0.9; otherwise move fader 1 or use ~fuente.set(\gain, value).
(Routine({ 25.do { ("level: " ++ ~oido[\toque].round(0.01) ++ "   brightness: "
	++ ~oido[\brillo].round(0.01)).postln; 0.2.wait } }).play;)

// Stop everything
(~rNivel.stop; ~rForma.stop; ~capas.do(_.stop); OSCdef(\guit).free; OSCdef(\ataque).free;
~gFx.freeAll; ~memA.free; ~memB.free; ~escucha.free; ~fuente.free; ~master.free;)
