// SpinDelayB: live 3D audio effect for SuperCollider (scsynth)
//
// Mono input -> first-order B-format output (W, X, Y, Z; FuMa, like PanB).
// A multi-tap delay line in which every tap is encoded in ambisonics at its own
// direction. The constellation of taps rotates around the listener at `rate` Hz,
// so each echo returns from a different point in space.
//
// Design rules:
//   * Delay times are set, not swept. When `base` or `stretch` change, the taps
//     crossfade (amplitude only) from the old times to the new ones: no glissando.
//   * All changes of direction are changes of gain, never of pitch.
//
// Inputs:
//   0 in        audio  mono signal
//   1 base      ctrl   delay of tap 1 in seconds (tap k = base * k * stretch^(k-1))
//   2 stretch   ctrl   geometric spacing of the taps (1 = equal spacing)
//   3 rate      ctrl   rotation speed of the constellation, Hz (can be negative)
//   4 spread    ctrl   azimuth step between consecutive taps, radians
//   5 elev      ctrl   elevation of the constellation, radians (-pi/2 .. pi/2)
//   6 tilt      ctrl   extra elevation per tap, radians (spirals up or down)
//   7 feedback  ctrl   0..0.95, last tap fed back into the line
//   8 damp      ctrl   0..1, one-pole low-pass inside the feedback path
//   9 numTaps   init   1..8
//  10 maxDelay  init   seconds of memory to allocate

#include "SC_PlugIn.hpp"
#include <cmath>
#include <algorithm>

static InterfaceTable* ft;

namespace {

constexpr int kMaxTaps = 8;
constexpr float kTwoPi = 6.28318530717958647692f;
constexpr float kSqrt1_2 = 0.70710678118654752440f;

// Length of the crossfade between old and new delay times, in seconds.
constexpr float kXfadeSecs = 0.1f;

class SpinDelayB : public SCUnit {
public:
    SpinDelayB() {
        mNumTaps = std::clamp(static_cast<int>(in0(9)), 1, kMaxTaps);
        const float maxDelay = std::max(0.01f, in0(10));

        // Power-of-two buffer, so that indices wrap with a bit mask.
        const int wanted = static_cast<int>(std::ceil(maxDelay * sampleRate())) + 4;
        int size = 1;
        while (size < wanted) size <<= 1;
        mSize = size;
        mMask = size - 1;

        // RTAlloc takes memory from the real-time pool: malloc/new could block the audio thread.
        mBuf = static_cast<float*>(RTAlloc(mWorld, sizeof(float) * mSize));
        if (!mBuf) {
            // Allocation failed: output silence instead of crashing.
            mSize = 0;
            set_calc_function<SpinDelayB, &SpinDelayB::silence>();
            return;
        }
        std::fill(mBuf, mBuf + mSize, 0.f);

        for (int k = 0; k < kMaxTaps; ++k) {
            mTapSamps[k] = targetTapSamps(k);
            mNextSamps[k] = mTapSamps[k];
        }

        // set_calc_function registers the function called for every block and also runs it
        // once for the initialisation sample. That run writes to the buffer and advances the
        // state, so everything is restored below; otherwise the first input sample would be
        // recorded twice and every echo would be doubled one sample apart.
        set_calc_function<SpinDelayB, &SpinDelayB::next>();

        mBuf[0] = 0.f;
        mWrite = 0;
        mPhase = 0.f;
        mDampState = 0.f;
        mXfade = 0.f;
        mFading = false;
    }

    ~SpinDelayB() {
        if (mBuf) RTFree(mWorld, mBuf);
    }

private:
    float* mBuf = nullptr;
    int mSize = 0;
    int mMask = 0;
    int mWrite = 0;
    int mNumTaps = 4;
    float mPhase = 0.f;   // rotation phase, radians
    float mDampState = 0.f;   // feedback low-pass memory
    float mTapSamps[kMaxTaps] = {};   // current delay of each tap, in samples

    // Crossfade state. These are members because a 100 ms fade lasts about 75 blocks of
    // 64 samples and has to survive from one call of next() to the following one.
    float mNextSamps[kMaxTaps] = {};   // delay we are fading to
    float mXfade = 0.f;   // 0 = old times, 1 = new times
    bool mFading = false;

    float targetTapSamps(int k) const {
        const float base = std::max(0.f, in0(1));
        const float stretch = std::max(0.1f, in0(2));
        const float secs = base * static_cast<float>(k + 1) * std::pow(stretch, static_cast<float>(k));
        const float maxSamps = static_cast<float>(mSize - 4);
        return std::clamp(secs * static_cast<float>(sampleRate()), 1.f, maxSamps);
    }

    // Linear-interpolated read, `d` samples (>= 1) behind the write head. The newest sample
    // is at mWrite-1, so we interpolate between floor(pos) and the next (newer) sample.
    inline float readAt(float d) const {
        const float pos = static_cast<float>(mWrite) - d;
        const float fl = std::floor(pos);
        const float frac = pos - fl;
        const int i0 = static_cast<int>(fl) & mMask;
        const int i1 = (i0 + 1) & mMask;
        return mBuf[i0] + frac * (mBuf[i1] - mBuf[i0]);
    }

    void silence(int nSamples) {
        for (int c = 0; c < 4; ++c) {
            float* o = out(c);
            for (int i = 0; i < nSamples; ++i) o[i] = 0.f;
        }
    }

    void next(int nSamples) {
        const float* input = in(0);
        float* outW = out(0);
        float* outX = out(1);
        float* outY = out(2);
        float* outZ = out(3);

        const float rate = in0(3);
        const float spread = in0(4);
        const float elev = in0(5);
        const float tilt = in0(6);
        const float feedback = std::clamp(in0(7), 0.f, 0.95f);
        const float damp = std::clamp(in0(8), 0.f, 1.f);

        float targets[kMaxTaps];
        for (int k = 0; k < mNumTaps; ++k) targets[k] = targetTapSamps(k);

        // Once per block: start a crossfade if any tap should move by more than half a sample.
        // Changes that arrive during a fade are picked up when that fade has finished.
        if (!mFading) {
            bool cambia = false;
            for (int k = 0; k < mNumTaps; ++k)
                if (std::fabs(targets[k] - mTapSamps[k]) > 0.5f) cambia = true;
            if (cambia) {
                for (int k = 0; k < mNumTaps; ++k) mNextSamps[k] = targets[k];
                mXfade = 0.f;
                mFading = true;
            }
        }
        // Advance of the crossfade per sample.
        const float xfadeInc = 1.f / (kXfadeSecs * static_cast<float>(sampleRate()));

        // Direction gains are computed once per block and interpolated linearly inside it,
        // which avoids zipper noise.
        float gX0[kMaxTaps], gY0[kMaxTaps], gZ0[kMaxTaps];
        float gX1[kMaxTaps], gY1[kMaxTaps], gZ1[kMaxTaps];
        const float phaseInc = kTwoPi * rate * static_cast<float>(nSamples) / static_cast<float>(sampleRate());
        const float phase1 = mPhase + phaseInc;
        for (int k = 0; k < mNumTaps; ++k) {
            const float el = elev + tilt * static_cast<float>(k);
            const float ce = std::cos(el), se = std::sin(el);
            const float az0 = mPhase + spread * static_cast<float>(k);
            const float az1 = phase1 + spread * static_cast<float>(k);
            gX0[k] = std::cos(az0) * ce; gY0[k] = std::sin(az0) * ce; gZ0[k] = se;
            gX1[k] = std::cos(az1) * ce; gY1[k] = std::sin(az1) * ce; gZ1[k] = se;
        }
        mPhase = std::fmod(phase1, kTwoPi);

        const float tapGain = 1.f / std::sqrt(static_cast<float>(mNumTaps));
        const float invN = 1.f / static_cast<float>(nSamples);

        for (int i = 0; i < nSamples; ++i) {
            const float t = static_cast<float>(i) * invN;
            float w = 0.f, x = 0.f, y = 0.f, z = 0.f;
            float last = 0.f;

            for (int k = 0; k < mNumTaps; ++k) {
                // Both read points stand still; only their amplitudes change, so pitch never moves.
                // Without a fade in progress the second read is skipped.
                float s = readAt(mTapSamps[k]);
                if (mFading) s += mXfade * (readAt(mNextSamps[k]) - s);
                s *= tapGain;
                w += s * kSqrt1_2;
                x += s * (gX0[k] + t * (gX1[k] - gX0[k]));
                y += s * (gY0[k] + t * (gY1[k] - gY0[k]));
                z += s * (gZ0[k] + t * (gZ1[k] - gZ0[k]));
                last = s;
            }

            // Advance the fade once per sample. At 1 the new times become the current ones.
            if (mFading) {
                mXfade += xfadeInc;
                if (mXfade >= 1.f) {
                    for (int k = 0; k < mNumTaps; ++k) mTapSamps[k] = mNextSamps[k];
                    mXfade = 0.f;
                    mFading = false;
                }
            }

            // Feedback from the last tap, low-pass filtered.
            mDampState = last + damp * (mDampState - last);
            const float fb = mDampState * feedback / tapGain;

            // zapgremlins removes denormals: tiny numbers that the CPU processes very slowly.
            mBuf[mWrite] = zapgremlins(input[i] + fb);
            mWrite = (mWrite + 1) & mMask;

            outW[i] = w; outX[i] = x; outY[i] = y; outZ[i] = z;
        }
    }
};

}

PluginLoad(SpinDelayBUGens) {
    ft = inTable;
    registerUnit<SpinDelayB>(ft, "SpinDelayB", false);
}
