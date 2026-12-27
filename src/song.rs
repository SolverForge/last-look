//! Four stereo loops: lobby, Glass Wing, Winter Garden and Founder's Ball.
//! The garden's compound meter and the ballroom's waltz share the heist's
//! repeated-note leap. Their arrangements live in `suites`.
//!
//! Every note is a band-limited partial stack, doubled a few cents against
//! itself, run through a resonant state-variable low-pass - so each voice has
//! a body and a bite instead of a sine table's blur. The bus carries a
//! Schroeder reverb and a soft-clipped master.
//!
//! Track 0 - "Night in the Glass Wing": D minor at 84 BPM. An upright walks
//! the Dm9 - Bbmaj7 - Gm7 - A7 ring while the piano comps a Charleston, and
//! a cup-muted horn states the theme, then answers it a shade higher with
//! its own shadow underneath.
//!
//! Track 1 - "Vault Run": D minor at 132 BPM. The heist. Four-on-the-floor
//! kick, snare cracking two and four, a clavinet stabbing the offbeats, a
//! syncopated electric bass pushing the bar, and a dotted chip hook that
//! runs up into the loop point.

use std::f32::consts::TAU;

pub const SAMPLE_RATE: u32 = 44100;
const SR: f32 = SAMPLE_RATE as f32;

mod suites;

pub fn tracks() -> usize {
    4
}

#[derive(Clone, Copy, PartialEq)]
enum Voice {
    /// Piano: rich stack, fast attack, hammer noise, bright decay.
    Piano,
    /// Upright bass: wooden thump, dark filter, short sustain.
    Upright,
    /// Muted horn: cup-muted lead, narrow filter, breath at the attack.
    Mute,
    /// Clavinet: thin odd-harmonic pluck, snappy gate.
    Clav,
    /// Electric bass: round and even.
    Bass,
    /// Chip lead: square-ish, odd harmonics, bright.
    Chip,
    Harp,
    Flute,
    Strings,
    Reed,
}
use Voice::*;

/// Static per-voice tone: envelope shape, partial stack, detune in cents,
/// and the resonant low-pass the voice sits behind.
struct Tone {
    attack: f32,
    release: f32,
    hold_scale: f32,
    decay_pow: f32,
    partials: &'static [(f32, f32)],
    detune: f32,
    cutoff: f32,
    q: f32,
    level: f32,
}

const TONES: fn(Voice) -> Tone = |v| match v {
    Piano => Tone {
        attack: 0.002,
        release: 0.38,
        hold_scale: 0.9,
        decay_pow: 0.55,
        partials: &[
            (1.0, 1.0),
            (2.0, 0.50),
            (3.0, 0.26),
            (4.0, 0.15),
            (5.0, 0.09),
            (6.0, 0.06),
            (8.02, 0.05),
        ],
        detune: 3.0,
        cutoff: 2600.0,
        q: 0.35,
        level: 0.24,
    },
    Upright => Tone {
        attack: 0.006,
        release: 0.26,
        hold_scale: 0.8,
        decay_pow: 0.8,
        partials: &[(1.0, 1.0), (2.0, 0.34), (3.0, 0.12), (4.0, 0.05)],
        detune: 4.0,
        cutoff: 520.0,
        q: 0.55,
        level: 0.30,
    },
    Mute => Tone {
        attack: 0.02,
        release: 0.24,
        hold_scale: 0.92,
        decay_pow: 1.0,
        partials: &[(1.0, 1.0), (2.0, 0.40), (3.0, 0.20), (4.0, 0.10)],
        detune: 6.0,
        cutoff: 1900.0,
        q: 0.7,
        level: 0.22,
    },
    Clav => Tone {
        attack: 0.002,
        release: 0.11,
        hold_scale: 0.6,
        decay_pow: 0.45,
        partials: &[
            (1.0, 1.0),
            (3.0, 0.36),
            (5.0, 0.18),
            (7.0, 0.10),
            (9.0, 0.06),
        ],
        detune: 5.0,
        cutoff: 3200.0,
        q: 0.6,
        level: 0.20,
    },
    Bass => Tone {
        attack: 0.008,
        release: 0.20,
        hold_scale: 0.85,
        decay_pow: 0.9,
        partials: &[(1.0, 1.0), (2.0, 0.30), (3.0, 0.08)],
        detune: 2.0,
        cutoff: 420.0,
        q: 0.5,
        level: 0.30,
    },
    Harp => Tone {
        attack: 0.003,
        release: 0.65,
        hold_scale: 0.65,
        decay_pow: 1.65,
        partials: &[
            (1.0, 1.0),
            (2.0, 0.43),
            (3.01, 0.21),
            (5.02, 0.11),
            (7.04, 0.04),
        ],
        detune: 1.8,
        cutoff: 2950.0,
        q: 0.85,
        level: 0.25,
    },
    Flute => Tone {
        attack: 0.055,
        release: 0.19,
        hold_scale: 0.94,
        decay_pow: 0.35,
        partials: &[(1.0, 1.0), (2.0, 0.15), (3.0, 0.07)],
        detune: 3.2,
        cutoff: 1750.0,
        q: 0.95,
        level: 0.23,
    },
    Strings => Tone {
        attack: 0.061,
        release: 0.24,
        hold_scale: 0.96,
        decay_pow: 0.34,
        partials: &[
            (1.0, 1.0),
            (2.0, 0.57),
            (3.0, 0.32),
            (4.0, 0.22),
            (5.0, 0.17),
            (6.0, 0.12),
            (7.0, 0.09),
        ],
        detune: 9.0,
        cutoff: 2200.0,
        q: 0.92,
        level: 0.19,
    },
    Reed => Tone {
        attack: 0.022,
        release: 0.11,
        hold_scale: 0.9,
        decay_pow: 0.48,
        partials: &[
            (1.0, 1.0),
            (2.0, 0.08),
            (3.0, 0.47),
            (5.0, 0.22),
            (7.0, 0.07),
        ],
        detune: 2.0,
        cutoff: 1800.0,
        q: 0.81,
        level: 0.21,
    },
    Chip => Tone {
        attack: 0.003,
        release: 0.10,
        hold_scale: 0.7,
        decay_pow: 0.4,
        partials: &[
            (1.0, 1.0),
            (3.0, 0.33),
            (5.0, 0.2),
            (7.0, 0.14),
            (9.0, 0.08),
        ],
        detune: 7.0,
        cutoff: 4500.0,
        q: 0.4,
        level: 0.24,
    },
};

/// A deterministic noise source: PCG-style stepping, reproducible everywhere.
struct Noise(u64);

impl Noise {
    fn next(&mut self) -> f32 {
        self.0 = self
            .0
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407);
        ((self.0 >> 33) as i32 as f32 / (1 << 30) as f32) - 1.0
    }
}

/// Score paper: a stereo buffer, written at absolute frame positions so no
/// accumulated rounding ever drifts against the loop.
struct Paper {
    buf: Vec<[f32; 2]>,
    bpm: f32,
}

impl Paper {
    fn new(beats: f32, bpm: f32) -> Self {
        let beat = 60.0 / bpm;
        Self {
            buf: vec![[0.0f32; 2]; (beats * beat * SR).round() as usize],
            bpm,
        }
    }

    fn frame_at(&self, beat: f32) -> usize {
        (beat as f64 * 60.0 * SAMPLE_RATE as f64 / self.bpm as f64).round() as usize
    }

    /// One note: key is a MIDI number, gate in beats, level in 0..1, pan -1..1.
    /// Two detuned oscillators per partial feed a resonant state-variable
    /// low-pass, so the stack keeps its pitch and gains a body.
    fn note(&mut self, v: Voice, beat: f32, key: u8, gate: f32, (level, pan): (f32, f32)) {
        let seconds = 60.0 / self.bpm;
        let start = self.frame_at(beat);
        if start >= self.buf.len() {
            return;
        }
        let tone = TONES(v);
        let hz = 440.0 * 2.0f32.powf((key as f32 - 69.0) / 12.0);
        let det = 2.0f32.powf(tone.detune / 1200.0);
        let hold = gate * seconds * tone.hold_scale;
        let lr = [
            ((1.0 - pan) * 0.5).sqrt() * level,
            ((1.0 + pan) * 0.5).sqrt() * level,
        ];
        let frames = ((hold + tone.release) * SR).min((self.buf.len() - start) as f32) as usize;
        // The Chamberlin SVF: a two-pole low-pass with a touch of the band
        // mixed back in, which is where the note's bite comes from.
        let f = 2.0 * (TAU * tone.cutoff / SR).sin();
        let q = tone.q;
        let mut low = 0.0f32;
        let mut band = 0.0f32;
        let mut rng = Noise(0x5EED_0000 | key as u64);
        for (i, frame) in self.buf[start..start + frames].iter_mut().enumerate() {
            let t = i as f32 / SR;
            let a = (t / tone.attack).min(1.0);
            let r = (1.0 - (t - hold).max(0.0) / tone.release).max(0.0);
            let decay = (1.0 - t / (hold + tone.release))
                .max(0.0)
                .powf(tone.decay_pow);
            let env = a * r * decay;
            // Two oscillators, a few cents apart: the beat between them is
            // the width of the voice.
            let mut sample = 0.0f32;
            for m in [1.0, det] {
                for (ratio, amp) in tone.partials {
                    sample += amp * (TAU * hz * m * ratio * t).sin();
                }
            }
            sample *= 0.5;
            // The piano's hammer: a crack of noise in the first few ms.
            if v == Piano && t < 0.009 {
                sample += 0.4 * rng.next() * (1.0 - t / 0.009);
            }
            // The muted horn breathes at the onset.
            if v == Mute && t < 0.05 {
                sample += 0.12 * rng.next() * (1.0 - t / 0.05);
            }
            let high = sample - low - q * band;
            band += f * high;
            low += f * band;
            let s = (low + q * band) * env * tone.level;
            frame[0] += s * lr[0];
            frame[1] += s * lr[1];
        }
    }

    /// A melody line: [(beat offset, key, gate)] from `beat`, one voice.
    fn line(&mut self, beat: f32, v: Voice, notes: &[(f32, u8, f32)], level: f32, pan: f32) {
        for (off, key, gate) in notes {
            self.note(v, beat + off, *key, *gate, (level, pan));
        }
    }

    /// A kick drum: a sine that drops two octaves, clicks at the onset.
    fn kick(&mut self, beat: f32, level: f32) {
        let start = self.frame_at(beat);
        if start >= self.buf.len() {
            return;
        }
        let frames = ((0.26 * SR) as usize).min(self.buf.len() - start);
        let mut rng = Noise(0x1C4);
        for (i, frame) in self.buf[start..start + frames].iter_mut().enumerate() {
            let t = i as f32 / SR;
            let hz = 46.0 + 120.0 * (-t * 26.0).exp();
            let env = (-t * 13.0).exp();
            let click = if t < 0.004 {
                0.5 * (1.0 - t / 0.004)
            } else {
                0.0
            };
            let s = ((TAU * hz * t).sin() + click * rng.next()) * env * level;
            frame[0] += s;
            frame[1] += s;
        }
    }

    /// A noise hit shaped by a decay, optional body tone (the snare).
    fn hit(&mut self, beat: f32, seconds: f32, level: f32, pan: f32, seed: u64, body: f32) {
        let start = self.frame_at(beat);
        if start >= self.buf.len() {
            return;
        }
        let frames = ((seconds * SR) as usize).min(self.buf.len() - start);
        let mut rng = Noise(seed);
        let lr = [
            ((1.0 - pan) * 0.5).sqrt() * level,
            ((1.0 + pan) * 0.5).sqrt() * level,
        ];
        for (i, frame) in self.buf[start..start + frames].iter_mut().enumerate() {
            let t = i as f32 / SR;
            let env = (-t * (2.6 / seconds)).exp();
            let mut s = rng.next() * env;
            if body > 0.0 {
                s += 0.5 * body * (TAU * 185.0 * t).sin() * (-t * 24.0).exp();
            }
            let s = s * 0.5;
            frame[0] += s * lr[0];
            frame[1] += s * lr[1];
        }
    }

    /// Ping-pong delay over the whole mix, reading across the loop seam so
    /// the echo of the last note is already playing at beat zero.
    fn pingpong(&mut self, time: f32, feedback: f32, cross: f32) {
        let d = (time * SR).round() as usize;
        let n = self.buf.len();
        let mut echo = vec![[0.0f32; 2]; n];
        for (i, e) in echo.iter_mut().enumerate() {
            let a = self.buf[(i + n - d) % n];
            let b = self.buf[(i + n - 2 * d) % n];
            e[0] = a[1] * cross + b[0];
            e[1] = a[0] * cross + b[1];
        }
        for (frame, e) in self.buf.iter_mut().zip(echo) {
            frame[0] += e[0] * feedback;
            frame[1] += e[1] * feedback;
        }
    }

    /// Schroeder reverb: four parallel combs into two series all-passes,
    /// slightly longer on the right channel. The loops run forward only,
    /// reading already-written samples, so nothing can loop back on itself.
    fn reverb(&mut self, mix: f32) {
        let n = self.buf.len();
        let combs: [(usize, f32); 4] = [(1116, 0.80), (1188, 0.77), (1277, 0.79), (1356, 0.81)];
        let mut wet = vec![[0.0f32; 2]; n];
        for (size, fb) in combs {
            for ch in 0..2 {
                let d = size + if ch == 1 { 47 } else { 0 };
                let mut y = vec![0.0f32; n];
                for (yv, dry) in y.iter_mut().zip(self.buf.iter()) {
                    *yv = dry[ch];
                }
                for i in d..n {
                    y[i] = self.buf[i][ch] + fb * y[i - d];
                }
                for (w, v) in wet.iter_mut().zip(y) {
                    w[ch] += v;
                }
            }
        }
        for (tap, g) in [(225usize, 0.5f32), (556, 0.5)] {
            for ch in 0..2 {
                let d = tap + if ch == 1 { 23 } else { 0 };
                let mut y = vec![0.0f32; n];
                for i in 0..n {
                    let x = wet[i][ch];
                    let past_x = if i >= d { wet[i - d][ch] } else { 0.0 };
                    let past_y = if i >= d { y[i - d] } else { 0.0 };
                    y[i] = -g * x + past_x + g * past_y;
                }
                for (w, v) in wet.iter_mut().zip(y) {
                    w[ch] = v;
                }
            }
        }
        let norm = 0.15;
        for (frame, w) in self.buf.iter_mut().zip(wet) {
            frame[0] += w[0] * mix * norm;
            frame[1] += w[1] * mix * norm;
        }
    }

    /// Soft-clip the mix and normalize to a healthy peak.
    fn master(&mut self, drive: f32) {
        let knee = drive.tanh();
        for frame in &mut self.buf {
            for c in frame.iter_mut() {
                *c = (*c * drive).tanh() / knee;
            }
        }
        let peak = self
            .buf
            .iter()
            .map(|f| f[0].abs().max(f[1].abs()))
            .fold(0.0f32, f32::max);
        let gain = if peak > 0.0 { 0.88 / peak } else { 1.0 };
        for frame in &mut self.buf {
            for c in frame.iter_mut() {
                *c *= gain;
            }
        }
    }
}

/// A deterministic per-note velocity: the same score plays the same
/// slightly-uneven velocities every run, which reads as hands, not a machine.
fn human(i: u64) -> f32 {
    let x = ((i as f32 + 0.5) * 12.99).sin() * 43758.55;
    0.85 + 0.30 * (x - x.floor())
}

/// The chord ring of the title: Dm9, Bbmaj7, Gm7, A7 - one slow turn of the
/// ring per half, the theme answering itself on the second turn.
const RING: [(u8, [u8; 5]); 4] = [
    (38, [62, 65, 69, 72, 76]), // D2  D4 F4 A4 C5 E5
    (34, [58, 62, 65, 69, 72]), // Bb1 Bb3 D4 F4 A4 C5
    (43, [62, 65, 67, 70, 74]), // G2  D4 F4 G4 Bb4 D5
    (45, [61, 64, 67, 70, 73]), // A2  C#4 E4 G4 Bb4 C#5
];

/// Track 0: the title, 48 beats at 84 BPM - a walking-noir theme.
fn marble() -> Vec<u8> {
    let mut m = Paper::new(48.0, 84.0);
    let mut n = 0u64;
    for half in 0..6 {
        let (root, chord) = RING[half % 4];
        let base = half as f32 * 8.0;
        // The upright walks: eight quarters through the chord tones.
        let shape = [0i8, 3, 5, 7, 9, 7, 5, 3];
        for (q, up) in shape.iter().enumerate() {
            n += 1;
            let key = root as i8 + up;
            m.note(
                Upright,
                base + q as f32,
                key as u8,
                0.9,
                (0.62 * human(n), 0.0),
            );
        }
        // Piano comping, Charleston: land on the one, lift on the and-of-two;
        // the ninth colors the second bar of every chord.
        for bar in 0..2 {
            let b = base + bar as f32 * 4.0;
            for (k, key) in chord.iter().enumerate() {
                n += 1;
                m.note(
                    Piano,
                    b + k as f32 * 0.02,
                    if bar == 1 && k == 4 { key + 2 } else { *key },
                    0.55,
                    (0.30 * human(n), if k % 2 == 0 { -0.28 } else { 0.28 }),
                );
                n += 1;
                m.note(
                    Piano,
                    b + 1.5 + k as f32 * 0.02,
                    *key,
                    0.45,
                    (0.20 * human(n), if k % 2 == 1 { -0.28 } else { 0.28 }),
                );
            }
        }
        // Brushes: a whisper of snare on two and four, a tick on every beat,
        // a swung pickup when the chord turns over.
        for b in 0..8u8 {
            if b % 4 == 1 || b % 4 == 3 {
                m.hit(base + b as f32, 0.14, 0.10, 0.12, 0xB12C0 + b as u64, 0.14);
            }
            m.hit(
                base + b as f32,
                0.05,
                0.055,
                if b % 2 == 0 { 0.4 } else { -0.4 },
                0x12DE + b as u64,
                0.0,
            );
            if b % 4 == 3 && half % 2 == 1 {
                m.hit(
                    base + b as f32 + 0.66,
                    0.10,
                    0.06,
                    -0.3,
                    0x5A1 + b as u64,
                    0.1,
                );
            }
        }
    }
    // The theme, muted horn: statement, then the turn answered by its own
    // shadow a fourth underneath, wide in the field.
    let theme: [(f32, u8, f32); 20] = [
        (0.0, 74, 2.6), // D5  over Dm
        (3.0, 77, 1.2), // F5
        (4.0, 76, 1.6), // E5
        (6.0, 74, 1.8),
        (8.0, 72, 2.4), // C5  over Bb
        (11.0, 74, 1.0),
        (12.0, 77, 2.8), // F5
        (16.0, 79, 2.4), // G5  over Gm
        (19.0, 77, 1.2),
        (20.0, 74, 1.8),
        (24.0, 73, 3.2), // C#5 over A7, the turn
        (28.0, 76, 1.4),
        (30.0, 77, 1.4),
        (32.0, 74, 3.0), // D5, restated
        (36.0, 70, 1.6), // Bb4
        (38.0, 72, 1.6),
        (40.0, 77, 2.2), // F5 over Bb
        (44.0, 76, 1.4), // E5 over A7
        (45.5, 73, 1.2),
        (46.0, 74, 1.9), // home, into the loop
    ];
    m.line(0.0, Mute, &theme, 0.62, 0.12);
    let shadow: Vec<(f32, u8, f32)> = theme
        .iter()
        .skip(12)
        .map(|(t, k, g)| (*t, k.saturating_sub(5), g * 0.5))
        .collect();
    m.line(0.0, Mute, &shadow, 0.26, -0.32);
    // A single high key right before the seam, the room's last glint.
    m.note(Piano, 46.5, 86, 0.0, (0.14, 0.4));
    m.reverb(0.30);
    m.pingpong(0.62, 0.16, 0.7);
    m.master(1.5);
    bake(&mut m)
}

/// Track 1: the heist, 32 beats at 132 BPM - clav drive, syncopated bass.
fn vault_run() -> Vec<u8> {
    let mut m = Paper::new(32.0, 132.0);
    let ring: [(f32, u8, [u8; 3]); 4] = [
        (0.0, 38, [62, 65, 69]),  // Dm
        (8.0, 34, [58, 62, 65]),  // Bb
        (16.0, 41, [65, 69, 72]), // F
        (24.0, 36, [60, 64, 67]), // C
    ];
    let mut n = 0u64;
    for (ci, (base, root, stab)) in ring.into_iter().enumerate() {
        for b in 0..8 {
            m.kick(base + b as f32, 0.42);
            if b % 4 == 1 || b % 4 == 3 {
                m.hit(base + b as f32, 0.16, 0.24, 0.05, 0xC0FFEE + b as u64, 0.55);
            }
        }
        for h in 0..16u8 {
            let open = ci % 2 == 1 && h == 9;
            m.hit(
                base + h as f32 * 0.5 + 0.5,
                if open { 0.30 } else { 0.045 },
                if open { 0.11 } else { 0.09 },
                if h % 2 == 0 { -0.35 } else { 0.35 },
                0xBEEF + h as u64,
                0.0,
            );
        }
        // The clav stabs the offbeats: sixteenth upbeats through the triad,
        // panned a hair wide so the drive has shoulders.
        for s in 0..16u8 {
            if s % 2 == 1 {
                let key = stab[(s / 2) as usize % 3] + 12;
                n += 1;
                m.note(
                    Clav,
                    base + s as f32 * 0.5,
                    key,
                    0.16,
                    (0.30 * human(n), if s % 4 == 1 { 0.3 } else { -0.3 }),
                );
            }
        }
        // The bass syncopates: root, octave, root, fifth, then a push into
        // the next bar - the pattern that makes the floor move.
        let steps: [(f32, i8); 10] = [
            (0.0, 0),
            (0.25, 0),
            (0.5, 12),
            (1.0, 0),
            (1.5, 7),
            (2.0, 0),
            (2.75, 12),
            (3.0, 7),
            (3.5, 5),
            (3.75, 3),
        ];
        for bar in 0..2 {
            for (t, up) in steps {
                n += 1;
                let key = (root as i8 + up).max(0) as u8;
                m.note(
                    Bass,
                    base + bar as f32 * 4.0 + t,
                    key,
                    0.22,
                    (0.52 * human(n), 0.0),
                );
            }
        }
    }
    // The chip hook: dotted, angular, one variation per chord, then a run up
    // into the loop point. The slap echo answers a sixteenth-and-a-half late.
    let phrases: [&[(f32, u8, f32)]; 4] = [
        &[
            (0.0, 74, 0.75),
            (0.75, 74, 0.25),
            (1.0, 81, 0.5),
            (1.5, 79, 0.5),
            (2.0, 77, 0.9),
            (3.5, 74, 0.4),
            (4.0, 76, 0.5),
            (5.0, 77, 0.5),
            (6.0, 79, 1.4),
            (7.5, 77, 0.4),
        ],
        &[
            (8.0, 70, 0.75),
            (8.75, 70, 0.25),
            (9.0, 77, 0.5),
            (9.5, 76, 0.5),
            (10.0, 74, 0.9),
            (11.5, 70, 0.4),
            (12.0, 72, 0.5),
            (13.0, 74, 0.5),
            (14.0, 77, 1.2),
            (15.5, 76, 0.4),
        ],
        &[
            (16.0, 69, 0.75),
            (16.75, 69, 0.25),
            (17.0, 76, 0.5),
            (17.5, 77, 0.5),
            (18.0, 76, 0.9),
            (19.5, 72, 0.4),
            (20.0, 69, 0.5),
            (21.0, 72, 0.5),
            (22.0, 76, 1.2),
            (23.5, 77, 0.4),
        ],
        &[
            (24.0, 72, 0.7),
            (24.75, 72, 0.25),
            (25.0, 79, 0.5),
            (25.5, 76, 0.5),
            (26.0, 72, 0.8),
            (27.0, 74, 0.4),
            (28.0, 77, 0.4),
            (28.5, 79, 0.4),
            (29.0, 81, 0.4),
            (29.5, 82, 0.4),
            (30.0, 84, 1.6),
            (31.5, 86, 0.4),
        ],
    ];
    for phrase in phrases {
        m.line(0.0, Chip, phrase, 0.62, 0.12);
    }
    let mut echo: Vec<(f32, u8, f32)> = Vec::new();
    for phrase in phrases {
        for (t, k, gate) in phrase.iter() {
            echo.push((t + 0.375, k - 12, gate * 0.28));
        }
    }
    m.line(0.0, Chip, &echo, 0.24, -0.28);
    m.reverb(0.18);
    m.pingpong(0.34, 0.20, 0.5);
    m.master(1.7);
    m.reverb(0.30);
    m.pingpong(0.62, 0.16, 0.7);
    m.master(1.5);
    bake(&mut m)
}

/// Clamp to full scale and write interleaved 16-bit little-endian PCM.
fn bake(m: &mut Paper) -> Vec<u8> {
    // Delay and room tails may still carry DC at the cut. Taper only
    // the boundary samples; never shorten the bar to force a zero crossing.
    let last = m.buf.len() - 1;
    for i in 0..441 {
        let ramp = i as f32 / 441.0;
        for channel in 0..2 {
            m.buf[last - i][channel] *= ramp;
            m.buf[i][channel] *= (ramp * 10.0).min(1.0);
        }
    }
    let mut out = Vec::with_capacity(m.buf.len() * 4);
    for frame in &m.buf {
        for c in frame {
            out.extend_from_slice(&((c.clamp(-1.0, 1.0) * 32767.0) as i16).to_le_bytes());
        }
    }
    out
}

/// The looped stereo score of track `which` as interleaved 16-bit PCM.
pub fn pcm(which: usize) -> Vec<u8> {
    match which {
        1 => vault_run(),
        2 => suites::glasshouse(),
        3 => suites::audit(),
        _ => marble(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn stereo_scores_have_distinct_openings_and_quiet_seams() {
        let mut openings = Vec::new();
        for t in 0..tracks() {
            let data = pcm(t);
            assert_eq!(data.len(), [1512000, 641455, 1323000, 1323000][t] * 4);
            assert_eq!(&data[..4], &[0; 4]);
            assert_eq!(&data[data.len() - 4..], &[0; 4]);
            let opening = data[..4096].to_vec();
            assert!(!openings.contains(&opening));
            openings.push(opening);
            assert!(!data.is_empty(), "track {t} rendered no audio");
            assert_eq!(data.len() % 4, 0, "track {t} is not whole frames");
            // A silent loop is a bug: the score must actually sound.
            let loud = data
                .as_chunks::<2>()
                .0
                .iter()
                .take(4096)
                .any(|c| i16::from_le_bytes(*c).abs() > 200);
            assert!(loud, "track {t} starts silent");
        }
    }
}
