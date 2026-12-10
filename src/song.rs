//! After hours in the Glass Wing, in the demoscene's way: two scores rendered
//! once into stereo buffers, written as absolute score positions on paper, and
//! looped for as long as the museum stays dark.
//!
//! Track 0 - "Night in the Glass Wing": D minor at 84 BPM, a slow chord ring
//! (Dm7 - Fmaj7 - C - Bbmaj7) under a breathy vox lead, a cascading harp
//! ostinato, deep sub roots and glass bells. The title and every ending.
//!
//! Track 1 - "Vault Run": D minor at 132 BPM. The heist. A chip arp drives
//! the Dm - Bb - F - C ring, kick and snare cut the bar in halves, noise
//! hats tick the offbeats, and a pulse lead answers every phrase.

use std::f32::consts::TAU;

pub const SAMPLE_RATE: u32 = 44100;
const SR: f32 = SAMPLE_RATE as f32;

pub fn tracks() -> usize {
    2
}

#[derive(Clone, Copy, PartialEq)]
enum Voice {
    Felt,
    Wire,
    Glass,
    Bass,
    /// Chip lead: band-limited square, odd harmonics only.
    Chip,
    /// Pulse arp: brighter square one register down.
    Pulse,
    /// Vox: two detuned sines beating, a slow vibrato through the tail.
    Vox,
}
use Voice::*;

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
    fn note(&mut self, v: Voice, beat: f32, key: u8, gate: f32, (level, pan): (f32, f32)) {
        let seconds = 60.0 / self.bpm;
        let start = self.frame_at(beat);
        if start >= self.buf.len() {
            return;
        }
        let hz = 440.0 * 2.0f32.powf((key as f32 - 69.0) / 12.0);
        let (attack, release, hold_scale) = match v {
            Glass => (0.005, 0.55, 0.12),
            Bass => (0.018, 0.30, 0.8),
            Wire => (0.006, 0.42, 0.9),
            Felt => (0.007, 0.48, 0.9),
            Chip => (0.004, 0.10, 0.75),
            Pulse => (0.003, 0.07, 0.55),
            Vox => (0.30, 0.90, 1.0),
        };
        let hold = gate * seconds * hold_scale;
        let lr = [
            ((1.0 - pan) * 0.5).sqrt() * level,
            ((1.0 + pan) * 0.5).sqrt() * level,
        ];
        let frames = ((hold + release) * SR).min((self.buf.len() - start) as f32) as usize;
        // Band-limited partial stacks: softened saws for strings, odd
        // harmonics for the chip pulses, inharmonic shimmer for glass.
        let partials: &[(f32, f32)] = match v {
            Wire => &[(1.0, 1.0), (2.0, 0.42), (3.0, 0.18), (4.0, 0.09)],
            Felt => &[(1.0, 1.0), (2.0, 0.3), (4.0, 0.1)],
            Glass => &[(2.0, 1.0), (5.03, 0.35), (7.02, 0.14)],
            Bass => &[(1.0, 1.0), (2.0, 0.35)],
            Chip => &[
                (1.0, 1.0),
                (3.0, 0.33),
                (5.0, 0.2),
                (7.0, 0.14),
                (9.0, 0.08),
            ],
            Pulse => &[(1.0, 1.0), (3.0, 0.4), (5.0, 0.22), (7.0, 0.15)],
            Vox => &[(1.0, 1.0), (2.0, 0.18), (3.0, 0.06)],
        };
        for (i, frame) in self.buf[start..start + frames].iter_mut().enumerate() {
            let t = i as f32 / SR;
            let a = (t / attack).min(1.0);
            // The vox breathes: one slow vibrato through every partial.
            let vibrato = if v == Vox {
                1.0 + 0.006 * (TAU * 4.6 * t).sin()
            } else {
                1.0
            };
            let r = (1.0 - (t - hold).max(0.0) / release).max(0.0);
            // Wire and glass decay while they ring; the bow holds its level.
            let decay = match v {
                Wire | Glass => (1.0 - t / (hold + release)).max(0.0).powf(0.7),
                Chip | Pulse => (1.0 - t / (hold + release)).max(0.0).powf(0.4),
                _ => 1.0,
            };
            let env = a * r * decay;
            let sample: f32 = partials
                .iter()
                .map(|(m, l)| l * (TAU * hz * m * t * vibrato).sin())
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

    /// A kick drum: a sine that drops two octaves and lands.
    fn kick(&mut self, beat: f32, level: f32) {
        let start = self.frame_at(beat);
        if start >= self.buf.len() {
            return;
        }
        let frames = ((0.26 * SR) as usize).min(self.buf.len() - start);
        for (i, frame) in self.buf[start..start + frames].iter_mut().enumerate() {
            let t = i as f32 / SR;
            let hz = 48.0 + 112.0 * (-t * 24.0).exp();
            let env = (-t * 13.0).exp();
            let s = (TAU * hz * t).sin() * env * level;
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
}

/// A deterministic per-note velocity: the same score plays the same
/// slightly-uneven velocities every run, which reads as hands, not a machine.
fn human(i: u64) -> f32 {
    let x = ((i as f32 + 0.5) * 12.99).sin() * 43758.55;
    0.85 + 0.30 * (x - x.floor())
}

/// The chord ring of the night, four beats a bar, eight bars a chord:
/// Dm7, Fmaj7, C, Bbmaj7 - the title never touches the heist's progression.
const RING: [(u8, [u8; 4]); 4] = [
    (26, [50, 53, 57, 60]), // D2   D3 F3 A3 C4
    (29, [53, 57, 60, 64]), // F2   F3 A3 C4 E4
    (24, [48, 52, 55, 62]), // C2   C3 E3 G3 D4
    (34, [46, 50, 53, 60]), // Bb1  Bb2 D3 F3 C4
];

/// Track 0: the title, 48 beats at 84 BPM.
fn marble() -> Vec<u8> {
    let mut m = Paper::new(48.0, 84.0);
    let mut n = 0u64;
    for half in 0..6 {
        let (root, chord) = RING[half % 4];
        let base = half as f32 * 8.0;
        // The walking sub: root, fifth, octave, fifth - one slow line under
        // everything instead of a single held note.
        let steps = [(0.0, 0u8), (3.0, 7), (4.5, 12), (6.0, 7)];
        for (t, up) in steps {
            n += 1;
            m.note(Bass, base + t, root + up, 2.6, (0.17 * human(n), 0.0));
        }
        // Electric stabs with a slow strum: each voice enters a touch after
        // the last, and the ninth colors the second stab of every chord.
        for (k, key) in chord.iter().enumerate() {
            n += 1;
            m.note(
                Felt,
                base + 0.5 + k as f32 * 0.06,
                *key,
                1.6,
                (0.050 * human(n), if k % 2 == 0 { -0.3 } else { 0.3 }),
            );
            n += 1;
            m.note(
                Felt,
                base + 4.5 + k as f32 * 0.05,
                if k == 3 { *key + 2 } else { *key },
                1.2,
                (0.030 * human(n), if k % 2 == 1 { -0.3 } else { 0.3 }),
            );
            // A sustained whisper of the same tone holds the chord together.
            m.note(
                Felt,
                base,
                *key,
                7.6,
                (0.016, if k % 2 == 0 { -0.45 } else { 0.45 }),
            );
        }
        // Harp cascade: the chord spins upward in sixteenths, two turns,
        // each note with its own velocity.
        let cascade: Vec<(f32, u8, f32)> = (0..16)
            .map(|s| {
                n += 1;
                let order = [0usize, 1, 2, 3, 2, 1][s % 6];
                let oct = 12 * (s % 3 / 2) as u8;
                (s as f32 * 0.25, chord[order] + 12 + oct, 0.30 * human(n))
            })
            .collect();
        m.line(
            base,
            Wire,
            &cascade,
            0.048,
            if half % 2 == 0 { -0.2 } else { 0.2 },
        );
        // Glass bells answer the second half of every chord.
        m.note(Glass, base + 6.0, chord[3] + 24, 0.0, (0.040, 0.35));
    }
    // The vox lead: two phrases, an octave of night between them. The second
    // phrase carries a low harmony a fourth under it, wide in the field.
    let phrases: [&[(f32, u8, f32)]; 2] = [
        &[
            (0.0, 69, 5.5), // A4 under Dm7
            (8.0, 72, 3.5), // C5
            (12.0, 69, 3.0),
            (16.0, 67, 5.5), // G4 over C
            (24.0, 65, 7.0), // F4 over Bb
            (32.0, 69, 5.5),
            (40.0, 72, 6.5), // C5 home over Dm7
            (46.0, 74, 1.8), // D5, the look back
        ],
        &[
            (0.0, 77, 5.5), // F5, the octave up
            (8.0, 76, 3.0),
            (12.0, 72, 3.5),
            (16.0, 74, 5.5),
            (24.0, 70, 7.0), // Bb4
            (32.0, 72, 5.0),
            (38.0, 69, 2.0),
            (40.0, 69, 7.5), // A4, unresolved, into the loop
        ],
    ];
    m.line(0.0, Vox, phrases[0], 0.105, 0.1);
    m.line(0.0, Vox, phrases[1], 0.105, 0.1);
    let harmony: Vec<(f32, u8, f32)> = phrases[1]
        .iter()
        .map(|(t, k, gate)| (*t, k - 5, gate * 0.45))
        .collect();
    m.line(0.0, Vox, &harmony, 0.048, -0.3);
    // A shimmer of dust once per loop, right before the seam.
    m.hit(46.0, 3.5, 0.018, 0.0, 0x5EED, 0.0);
    // Two echo taps: one close, one wide, so the room has depth.
    m.pingpong(0.55, 0.30, 0.6);
    m.pingpong(1.05, 0.16, 0.8);
    bake(&mut m)
}

/// Track 1: the heist, 32 beats at 132 BPM.
fn vault_run() -> Vec<u8> {
    let mut m = Paper::new(32.0, 132.0);
    // The chord ring: Dm, Bb, F, C - eight beats each.
    let ring: [(f32, u8, u8); 4] = [(0.0, 38, 62), (8.0, 34, 58), (16.0, 41, 65), (24.0, 36, 60)];
    let mut n = 0u64;
    for (ci, (base, root, _)) in ring.into_iter().enumerate() {
        // Kick on every beat, snare cutting beats two and four of each bar.
        for b in 0..8 {
            m.kick(base + b as f32, 0.26);
            if b % 4 == 1 || b % 4 == 3 {
                m.hit(base + b as f32, 0.16, 0.16, 0.0, 0xC0FFEE + b as u64, 0.5);
            }
        }
        // Noise hats on the offbeats; every second chord gets an open hat
        // that rings over the bar line.
        for h in 0..16 {
            let open = ci % 2 == 1 && h == 9;
            m.hit(
                base + h as f32 * 0.5 + 0.5,
                if open { 0.30 } else { 0.045 },
                0.075,
                if h % 2 == 0 { -0.35 } else { 0.35 },
                0xBEEF + h as u64,
                0.0,
            );
        }
        // Pulse arp: root, octave, fifth, octave - sixteenths, forever. Every
        // fourth chord the pattern turns over into a falling wave so the loop
        // keeps breathing, and every note gets its own hand velocity.
        let shape = if ci % 4 == 3 {
            [12u8, 7, 0, 7]
        } else {
            [0u8, 12, 7, 12]
        };
        let arp: Vec<(f32, u8, f32)> = (0..32)
            .map(|s| {
                n += 1;
                (s as f32 * 0.25, root + 12 + shape[s % 4], 0.24 * human(n))
            })
            .collect();
        m.line(base, Pulse, &arp, 0.115, 0.0);
        // The running bass: eighths alternating root and fifth, felt through
        // the floor, so the bar pushes instead of sitting.
        let walk: Vec<(f32, u8, f32)> = (0..16)
            .map(|s| {
                n += 1;
                (
                    s as f32 * 0.5,
                    if s % 2 == 0 { root } else { root + 7 },
                    0.4 * human(n + 7),
                )
            })
            .collect();
        m.line(base, Bass, &walk, 0.115, 0.0);
    }
    // The chip lead answers every phrase.
    let phrases: [&[(f32, u8, f32)]; 4] = [
        &[
            (0.0, 74, 0.4),
            (0.5, 77, 0.4),
            (1.0, 81, 0.4),
            (1.5, 79, 0.4),
            (2.0, 77, 0.6),
            (3.0, 74, 0.4),
            (4.0, 76, 0.4),
            (4.5, 77, 0.4),
            (5.0, 79, 0.6),
            (6.0, 77, 0.4),
            (7.0, 74, 0.6),
        ],
        &[
            (8.0, 70, 0.4),
            (8.5, 74, 0.4),
            (9.0, 77, 0.4),
            (9.5, 74, 0.4),
            (10.0, 70, 0.6),
            (11.0, 74, 0.4),
            (12.0, 77, 0.4),
            (12.5, 79, 0.4),
            (13.0, 81, 0.6),
            (14.0, 79, 0.4),
            (15.0, 77, 0.6),
        ],
        &[
            (16.0, 69, 0.4),
            (16.5, 72, 0.4),
            (17.0, 77, 0.4),
            (17.5, 76, 0.4),
            (18.0, 72, 0.6),
            (19.0, 69, 0.4),
            (20.0, 76, 0.4),
            (20.5, 77, 0.4),
            (21.0, 79, 0.6),
            (22.0, 77, 0.4),
            (23.0, 76, 0.6),
        ],
        &[
            (24.0, 72, 0.4),
            (24.5, 76, 0.4),
            (25.0, 79, 0.4),
            (25.5, 76, 0.4),
            (26.0, 72, 0.6),
            (27.0, 76, 0.4),
            (28.0, 74, 0.4),
            (28.5, 77, 0.4),
            (29.0, 81, 0.4),
            (30.0, 84, 0.8),
            (31.0, 81, 0.6),
        ],
    ];
    for phrase in phrases {
        m.line(0.0, Chip, phrase, 0.130, 0.12);
    }
    // The lead's slap-back echo, quiet and wide, behind the phrases.
    let mut echo: Vec<(f32, u8, f32)> = Vec::new();
    for phrase in phrases {
        for (t, k, gate) in phrase.iter() {
            echo.push((t + 0.375, k - 12, gate * 0.30));
        }
    }
    m.line(0.0, Chip, &echo, 0.050, -0.25);
    m.pingpong(0.34, 0.26, 0.5);
    bake(&mut m)
}

/// Clamp to full scale and write interleaved 16-bit little-endian PCM.
fn bake(m: &mut Paper) -> Vec<u8> {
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
        0 => marble(),
        _ => vault_run(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn both_tracks_render_and_loop() {
        for t in 0..tracks() {
            let data = pcm(t);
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
