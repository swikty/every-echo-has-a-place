// JIResonatorB: live 3D audio effect for SuperCollider (scsynth)
//
// Mono input -> first-order B-format output (W, X, Y, Z; FuMa, like PanB).
// A bank of resonators tuned to fixed just-intonation ratios of a fundamental.
// Every resonator (partial) is encoded in ambisonics at its OWN direction, so the
// spectrum of the input is spread around the listener: the sound is not placed in
// space, it is opened up into space. The constellation of partials can rotate.
//
// Design rules:
//   * Pitches are fixed: `fund` and the ratios are read once, when the UGen is
//     created. To change harmony, start a new synth and crossfade amplitudes.
//   * Rotation, spread, elevation and brightness only change gains, never pitch.
//   * No noise and no randomness: the UGen is fully deterministic.
//
// Inputs:
//   0 in        audio  mono signal
//   1 fund      init   fundamental in Hz
//   2 decay     ctrl   ring time in seconds (time to fall 60 dB)
//   3 rate      ctrl   rotation speed of the constellation, Hz (can be negative)
//   4 spread    ctrl   azimuth step between consecutive partials, radians
//   5 elev      ctrl   elevation of the constellation, radians
//   6 tilt      ctrl   extra elevation per partial, radians (spiral)
//   7 bright    ctrl   0..1, gain of partial k is bright^k (1 = all equal)
//   8.. ratios  init   one input per partial (up to 24), e.g. 1, 9/8, 5/4, 3/2

#include "SC_PlugIn.hpp"
#include <cmath>
#include <algorithm>

static InterfaceTable* ft;

namespace {

constexpr int kMaxPartials = 24;
constexpr int kFirstRatio = 8;   // index of the first ratio input
constexpr double kTwoPi = 6.28318530717958647692;
constexpr float kSqrt1_2 = 0.70710678118654752440f;
constexpr float kHalfPi = 1.57079632679489661923f;

// Removes denormals (tiny numbers that the CPU processes very slowly) and absurdly large
// values from the recursive state. Double-precision version of SuperCollider's zapgremlins.
inline double zap(double x) {
    const double a = std::fabs(x);
    return (a > 1e-15 && a < 1e15) ? x : 0.0;
}

class JIResonatorB : public SCUnit {
public:
    JIResonatorB() {
        const double sr = sampleRate();
        const double fund = std::max(1.f, in0(1));

        // The ratios arrive as extra inputs, one per partial.
        mNum = std::clamp(numInputs() - kFirstRatio, 0, kMaxPartials);

        for (int k = 0; k < mNum; ++k) {
            const double freq = fund * static_cast<double>(in0(kFirstRatio + k));
            // Partials too close to the Nyquist frequency are muted instead of aliasing.
            mActive[k] = freq > 0.0 && freq < 0.45 * sr;
            // Pitch is fixed, so the resonator coefficient is computed only once.
            mCosW[k] = std::cos(kTwoPi * freq / sr);
            mY1[k] = mY2[k] = 0.0;
        }

        mR = radius(in0(2));
        mPhase = 0.f;
        computeGains(mPhase, mGW, mGX, mGY, mGZ);

        // set_calc_function also runs next() once for the initialisation sample, which changes
        // the state, so the state is restored afterwards. All arrays have a fixed size and live
        // inside the object: no RTAlloc is needed.
        set_calc_function<JIResonatorB, &JIResonatorB::next>();
        for (int k = 0; k < mNum; ++k) mY1[k] = mY2[k] = 0.0;
        mR = radius(in0(2));
        mPhase = 0.f;
        computeGains(mPhase, mGW, mGX, mGY, mGZ);
    }

private:
    int mNum = 0;
    bool mActive[kMaxPartials] = {};
    double mCosW[kMaxPartials] = {};
    // State of each resonator: its last two outputs. Double precision, because long decays
    // add up numbers that are almost equal and lose accuracy in single precision.
    double mY1[kMaxPartials] = {};
    double mY2[kMaxPartials] = {};
    double mR = 0.0;   // pole radius at the end of the previous block
    float mPhase = 0.f;   // rotation phase, radians
    // Direction gains at the end of the previous block. The next block starts exactly there,
    // so the interpolation has no jumps.
    float mGW[kMaxPartials] = {}, mGX[kMaxPartials] = {};
    float mGY[kMaxPartials] = {}, mGZ[kMaxPartials] = {};

    // Pole radius for a decay of `decay` seconds: each sample multiplies the amplitude by R,
    // and after decay*sr samples it must be 0.001 (-60 dB), so R^(decay*sr) = 0.001.
    double radius(float decay) const {
        const double secs = std::max(0.01, static_cast<double>(decay));
        return std::pow(0.001, 1.0 / (secs * sampleRate()));
    }

    // W, X, Y, Z gains of every partial for a given rotation phase. They include the brightness
    // (bright^k) and a normalisation that keeps the level independent of the number of partials.
    void computeGains(float phase, float* gW, float* gX, float* gY, float* gZ) const {
        const float spread = in0(4);
        const float elev = in0(5);
        const float tilt = in0(6);
        const float bright = std::clamp(in0(7), 0.f, 1.f);

        float amp[kMaxPartials];
        float a = 1.f, sumSq = 0.f;
        for (int k = 0; k < mNum; ++k) {
            amp[k] = mActive[k] ? a : 0.f;
            sumSq += amp[k] * amp[k];
            a *= bright;
        }
        const float norm = sumSq > 0.f ? 1.f / std::sqrt(sumSq) : 0.f;

        for (int k = 0; k < mNum; ++k) {
            const float g = amp[k] * norm;
            const float az = phase + spread * static_cast<float>(k);
            const float el = std::clamp(elev + tilt * static_cast<float>(k), -kHalfPi, kHalfPi);
            const float ce = std::cos(el);
            gW[k] = g * kSqrt1_2;   // FuMa: W carries the factor 0.707
            gX[k] = g * std::cos(az) * ce;
            gY[k] = g * std::sin(az) * ce;
            gZ[k] = g * std::sin(el);
        }
    }

    void next(int nSamples) {
        const float* input = in(0);
        float* outW = out(0);
        float* outX = out(1);
        float* outY = out(2);
        float* outZ = out(3);

        // Once per block: where the parameters have to arrive.
        const double r0 = mR;
        const double r1 = radius(in0(2));

        const float phase1 = mPhase + static_cast<float>(kTwoPi) * in0(3)
            * static_cast<float>(nSamples) / static_cast<float>(sampleRate());
        float gW1[kMaxPartials], gX1[kMaxPartials], gY1[kMaxPartials], gZ1[kMaxPartials];
        computeGains(phase1, gW1, gX1, gY1, gZ1);

        const float invN = 1.f / static_cast<float>(nSamples);

        for (int i = 0; i < nSamples; ++i) {
            const float t = static_cast<float>(i) * invN;
            const double x = input[i];

            // Interpolated radius. It changes how long the resonance lasts, never its pitch.
            const double r = r0 + static_cast<double>(t) * (r1 - r0);
            const double b1 = 2.0 * r;
            const double b2 = -r * r;
            // Long resonances accumulate more energy; sqrt(1 - R^2) compensates for it.
            const float level = static_cast<float>(std::sqrt(1.0 - r * r));

            float w = 0.f, xx = 0.f, y = 0.f, z = 0.f;
            for (int k = 0; k < mNum; ++k) {
                if (!mActive[k]) continue;
                // Two-pole resonator (as in Ringz): y0 = in + 2R cos(w) y1 - R^2 y2. The output is
                // y0 - y2, which removes DC and the extreme highs.
                const double y0 = x + b1 * mCosW[k] * mY1[k] + b2 * mY2[k];
                const float s = static_cast<float>(y0 - mY2[k]) * level;
                mY2[k] = mY1[k];
                mY1[k] = y0;

                // B-format encoding with gains interpolated inside the block.
                w  += s * (mGW[k] + t * (gW1[k] - mGW[k]));
                xx += s * (mGX[k] + t * (gX1[k] - mGX[k]));
                y  += s * (mGY[k] + t * (gY1[k] - mGY[k]));
                z  += s * (mGZ[k] + t * (gZ1[k] - mGZ[k]));
            }
            outW[i] = w; outX[i] = xx; outY[i] = y; outZ[i] = z;
        }

        // Keep the state for the next block.
        mR = r1;
        mPhase = std::fmod(phase1, static_cast<float>(kTwoPi));
        for (int k = 0; k < mNum; ++k) {
            mGW[k] = gW1[k]; mGX[k] = gX1[k]; mGY[k] = gY1[k]; mGZ[k] = gZ1[k];
            mY1[k] = zap(mY1[k]);
            mY2[k] = zap(mY2[k]);
        }
    }
};

}

PluginLoad(JIResonatorBUGens) {
    ft = inTable;
    registerUnit<JIResonatorB>(ft, "JIResonatorB", false);
}
