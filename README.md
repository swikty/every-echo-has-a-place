# Every Echo Has a Place

Live 3D audio effects for prepared electric guitar, in SuperCollider and C++.
Prototype by Francisco Javier Trabalón Ruiz, prepared for the ligeti center residency 2027
(project 4, *Live 3D-Audio Effects*).

The idea: the effect itself is spatial. An echo or a resonance is not processed first and
placed in space afterwards; every echo and every partial has its own direction.

## Contents

| Path | What it is |
|---|---|
| `plugins/SpinDelayB` | UGen in C++: multi-tap delay, each echo encoded at its own direction, the whole constellation rotates |
| `plugins/JIResonatorB` | UGen in C++: up to 24 resonators in just intonation, each partial at its own direction |
| `sc/every_echo_has_a_place.scd` | The performance system: listening, two memories, eighteen layers, fourteen blocks |
| `sc/example_*.scd` | A short listening example for each UGen |
| `tests/` | Offline renders with automatic analysis |

Both UGens take a mono input and return first-order B-format (W, X, Y, Z; FuMa, like `PanB`).

## Build (macOS)

Needs CMake, a C++17 compiler and the SuperCollider **source** of exactly the version you
have installed (only the headers are used). For 3.14.1:

```bash
git clone --depth 1 --branch Version-3.14.1 https://github.com/supercollider/supercollider.git ~/src/supercollider

cmake -B build -DSC_PATH=$HOME/src/supercollider -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_INSTALL_PREFIX="$HOME/Library/Application Support/SuperCollider/Extensions"
cmake --build build
cmake --install build
```

Then recompile the class library in SuperCollider. If the server reports a different plugin
API version, the source and the installed version do not match.

Only macOS and scsynth have been tested.

## Play

Open `sc/every_echo_has_a_place.scd`, evaluate block 1 and then block 2. It also needs
[sc3-plugins](https://github.com/supercollider/sc3-plugins) (for `NHHall`). Use headphones: the
stereo output is an approximate binaural decoding.

- Without a guitar it plays with simulated strings. Put a recording called `guitar.wav` next to
  the file to use it instead.
- With a guitar: `~conGuitarra = true` and the name of your interface in `~nombreEntrada`.
- Block 3 of the file has commands to change block, freeze the memory or hear one layer alone.

## Tests

```bash
SCLANG=/Applications/SuperCollider.app/Contents/MacOS/sclang bash tests/run_tests.sh
```

- `crossfade`: when the delay time of `SpinDelayB` changes, the pitch of the echo does not move
  and the echo ends at the new time.
- `resonator`: pitches, directions, decay time and rotation of `JIResonatorB`.

## Status and known limits

- Work in progress. The system has been developed with a recording of my own guitar playing;
  it has not yet been played in a concert with live input.
- First-order ambisonics only. Higher orders and decoding for a 30-loudspeaker array are the
  next step.
- The controller map (`~ccFader`, `~ccKnob`, `~ccBoton`) is assumed, not checked with the device.
- In offline (NRT) renders, scsynth 3.14.1 may crash on exit, after the file has been written,
  if a synth that owns a delay line is still running. The stock `DelayN` does the same; freeing
  the synth before the end avoids it.
- The UGens were developed with the help of an AI coding assistant and checked with the tests
  above.

## Glossary

Names in the code are in Spanish.

| Name | Meaning | Name | Meaning |
|---|---|---|---|
| `dron` | drone | `golpe` | hit |
| `corpus` | grain body | `pulso` | pulse |
| `esquirla` | splinter | `gliss` | glissando mass |
| `morfo` | spectral morph | `silbo` | whistle, feedback tone |
| `halo` | halo | `grava` | gravel, low noise |
| `acorde` | chord | `chispa` | spark |
| `campana` | bell | `coral` | chorale, frozen spectrum |
| `muela` | grinder | `rafaga` | burst |
| `ecoRed` | echo network | `insecto` | insect |
| `partes` | blocks of the piece | `secciones` | sections, characters |
| `estratos` | background strata | `suceso` | event |
| `niv` | level | `sala` / `seco` | reverb / dry |

## Licence

GPL-3.0, the same licence as SuperCollider. See `LICENSE`.
