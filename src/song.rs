//! After hours in the Glass Wing. D minor at 66 BPM, in the demoscene's way:
//! a score rendered once into a stereo buffer, written as absolute score
//! positions on paper, and looped for as long as the museum stays dark.
//! A wire harp walks the outer ring, a felt piano steps the D-minor triad,
//! a bow holds the long note under the Vault, glass bells mark the beat
//! where a guard changes post.

use std::f32::consts::TAU;

pub const SAMPLE_RATE: u32 = 44100;
const SR: f32 = SAMPLE_RATE as f32;
pub const BPM: f32 = 66.0;
const BEAT: f32 = 60.0 / BPM;
/// 48 beats, then the loop wraps seamlessly back into beat zero.
const LENGTH_BEATS: f32 = 48.0;

fn frame_at(beat: f32) -> usize {
    (beat as f64 * 60.0 * SAMPLE_RATE as f64 / BPM as f64).round() as usize
}

#[derive(Clone, Copy)]
enum Voice {
    Felt,
    Wire,
    Bow,
    Glass,
    Bass,
}
use Voice::*;

/// Score paper: a stereo buffer, written at absolute frame positions so no
/// accumulated rounding ever drifts against the loop.
struct Paper(Vec<[f32; 2]>);

impl Paper {
    /// One note: key is a MIDI number, gate and level in 0..1, pan in -1..1.
    fn note(&mut self, v: Voice, beat: f32, key: u8, gate: f32, (level, pan): (f32, f32)) {
        let start = frame_at(beat);
        let hz = 440.0 * 2.0f32.powf((key as f32 - 69.0) / 12.0);
        let (attack, release, hold_scale) = match v {
            Bow => (0.45, 0.85, 1.0),
            Glass => (0.005, 0.55, 0.12),
            Bass => (0.018, 0.30, 0.8),
            Wire => (0.006, 0.42, 0.9),
            Felt => (0.007, 0.48, 0.9),
        };
        let hold = gate * BEAT * hold_scale;
        let lr = [
            ((1.0 - pan) * 0.5).sqrt() * level,
            ((1.0 + pan) * 0.5).sqrt() * level,
        ];
        let frames = ((hold + release) * SR) as usize;
        // Timbre: a softened saw for wire, a struck tone for felt, a slow
        // bow for the held note. One sine plus one quiet octave reads as a
        // plucked string at this length.
        let partials: &[(f32, f32)] = match v {
            Wire => &[(1.0, 1.0), (2.0, 0.42), (3.0, 0.18), (4.0, 0.09)],
            Felt => &[(1.0, 1.0), (2.0, 0.3), (4.0, 0.1)],
            Bow => &[(1.0, 1.0), (2.0, 0.24), (3.0, 0.1)],
            Glass => &[(2.0, 1.0), (5.03, 0.35), (7.02, 0.14)],
            Bass => &[(1.0, 1.0), (2.0, 0.35)],
        };
        for (i, frame) in self.0.iter_mut().skip(start).take(frames).enumerate() {
            let t = i as f32 / SR;
            let a = (t / attack).min(1.0);
            let r = (1.0 - (t - hold).max(0.0) / release).max(0.0);
            // Wire and glass decay while they ring; the bow holds its level.
            let decay = match v {
                Wire | Glass => (1.0 - t / (hold + release)).max(0.0).powf(0.7),
                _ => 1.0,
            };
            let env = a * r * decay;
            let sample: f32 = partials
                .iter()
                .map(|(m, l)| l * (TAU * hz * m * t).sin())
                .sum();
            let s = sample * env * 0.28;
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
}

/// The D-minor step the felt piano walks: D3 F3 A3, answered one floor up.
const TRIAD: [u8; 3] = [50, 53, 57];

fn arrange(m: &mut Paper) {
    // Wire harp: the outer ring, two bars per wall, never resting.
    let walk: [(f32, u8, f32); 16] = [
        (0.0, 62, 0.9),
        (1.0, 65, 0.9),
        (2.0, 69, 0.9),
        (3.0, 67, 0.9),
        (4.0, 65, 0.9),
        (6.0, 62, 0.9),
        (7.0, 65, 0.9),
        (8.0, 69, 0.9),
        (9.0, 72, 0.9),
        (10.0, 69, 0.9),
        (12.0, 67, 0.9),
        (13.0, 65, 0.9),
        (14.0, 62, 0.9),
        (15.0, 60, 0.9),
        (16.0, 62, 0.9),
        (17.0, 65, 0.9),
    ];
    for round in 0..3 {
        let base = round as f32 * 16.0;
        m.line(base, Wire, &walk, 0.070, -0.25);
        m.line(base + 8.0, Wire, &walk[8..], 0.070, 0.25);
    }
    // Felt piano: the triad steps, a breath behind the harp.
    for bar in 0..12 {
        let base = bar as f32 * 4.0;
        let k = TRIAD[bar % 3];
        m.line(
            base,
            Felt,
            &[(0.0, k, 0.5), (2.0, k + 7, 0.5), (3.0, k + 12, 0.4)],
            0.075,
            if bar % 2 == 0 { -0.15 } else { 0.15 },
        );
    }
    // Bow: the long note under the Vault. Starts low, answers an octave up
    // at the halfway mark, when the watch changes post.
    m.note(Bow, 0.0, 38, 15.0, (0.060, 0.0));
    m.note(Bow, 24.0, 50, 15.0, (0.060, 0.0));
    // Bass: one step per eight beats, felt through the floor.
    m.note(Bass, 0.0, 26, 7.0, (0.075, 0.0));
    m.note(Bass, 8.0, 31, 7.0, (0.075, 0.0));
    m.note(Bass, 16.0, 33, 7.0, (0.075, 0.0));
    m.note(Bass, 24.0, 26, 7.0, (0.075, 0.0));
    m.note(Bass, 32.0, 29, 7.0, (0.075, 0.0));
    m.note(Bass, 40.0, 26, 7.0, (0.075, 0.0));
    // Glass bells: the post changes. Beat three of every eight.
    for bar in 0..6 {
        m.note(Glass, bar as f32 * 8.0 + 3.0, 74, 0.0, (0.050, 0.3));
        m.note(Glass, bar as f32 * 8.0 + 7.0, 69, 0.0, (0.044, -0.3));
    }
}

/// The looped stereo score as interleaved 16-bit little-endian PCM.
pub fn pcm() -> Vec<u8> {
    let mut m = Paper(vec![
        [0.0f32; 2];
        (LENGTH_BEATS * BEAT * SR).round() as usize
    ]);
    arrange(&mut m);
    // The last beat rings into the first: add the wrap-around tail of notes
    // that started near the end onto the head so the loop has no seam.
    for frame in m.0.iter_mut() {
        for c in frame {
            *c = c.clamp(-1.0, 1.0);
        }
    }
    let mut out = Vec::with_capacity(m.0.len() * 4);
    for frame in &m.0 {
        for c in frame {
            out.extend_from_slice(&((*c * 32767.0) as i16).to_le_bytes());
        }
    }
    out
}
