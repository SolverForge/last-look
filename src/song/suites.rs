use super::*;

// Under Glass: E Dorian, two groups of three eighths. The harp changes
// direction at the bridge. The raised B7 third leads back to E minor.
#[rustfmt::skip]
const GARDEN: [(u8,[u8;4]);16] = [
    (40,[55,59,64,66]), (45,[57,61,64,67]), (38,[54,57,62,66]), (43,[55,59,62,66]),
    (37,[55,59,61,64]), (42,[54,57,61,64]), (45,[55,57,61,64]), (35,[54,57,63,66]),
    (43,[55,59,62,66]), (38,[54,57,62,64]), (45,[57,61,64,67]), (40,[55,59,64,66]),
    (42,[54,57,61,64]), (45,[55,57,61,64]), (35,[54,57,64,66]), (35,[54,57,63,66]),
];

// Eighth-note position, pitch, length. The repeated note and leap are
// answered by the harp instead of doubled on the downbeat.
#[rustfmt::skip]
const AIR: &[(u8,u8,u8)] = &[
    (0,76,2),(2,76,1),(3,83,2),(5,81,1),(6,79,3),(10,76,2),
    (12,78,3),(15,74,2),(17,76,1),(18,79,4),
    (24,76,2),(27,73,2),(29,71,1),(30,69,3),(34,73,2),
    (36,76,2),(38,78,1),(39,79,2),(42,78,3),(45,75,2),
    (48,71,3),(51,74,1),(52,78,1),(53,79,1),(54,81,4),
    (60,79,2),(62,76,1),(63,73,2),(65,74,1),(66,76,4),
    (72,78,1),(73,76,1),(74,73,1),(75,69,2),(78,73,3),(81,76,2),
    (84,78,2),(86,81,1),(87,76,3),(90,75,3),(94,71,1),(95,75,1),
];

pub(super) fn glasshouse() -> Vec<u8> {
    let mut m = Paper::new(48.0, 96.0);
    for (bar, (bass, chord)) in GARDEN.into_iter().enumerate() {
        let t = bar as f32 * 3.0;
        m.note(Upright, t, bass, 1.35, (0.53, 0.0));
        let ripple = match bar {
            7 | 15 => &[0, 2, 1][..],
            8..=11 => &[3, 2, 1, 2, 0, 1],
            _ if bar % 2 == 0 => &[0, 1, 2, 3, 2, 1],
            _ => &[0, 2, 1, 3, 1],
        };
        for (slot, &index) in ripple.iter().enumerate() {
            let pan = if slot % 2 == 0 { -0.46 } else { 0.39 };
            let accent = if slot % 3 == 0 { 0.49 } else { 0.34 };
            m.note(
                Harp,
                t + slot as f32 * 0.5,
                chord[index],
                0.65,
                (accent, pan),
            );
        }
        if bar % 4 == 3 {
            m.line(
                t,
                Harp,
                &[(1.5, chord[1] + 12, 0.34), (1.75, chord[2] + 12, 0.47)],
                0.33,
                0.55,
            );
        } else {
            m.note(Strings, t + 1.48, chord[0] - 12, 1.33, (0.31, 0.21));
        }
    }
    for &(slot, key, len) in AIR {
        m.note(
            Flute,
            slot as f32 * 0.5,
            key,
            len as f32 * 0.48,
            (0.5, -0.09),
        );
    }
    m.pingpong(0.4167, 0.18, 0.74);
    m.reverb(0.32);
    m.master(1.45);
    bake(&mut m)
}

// The Last Receipt: G minor, 3/4. The piano's second beat is early,
// the third late. In the middle eight the orchestra steals the tune.
#[rustfmt::skip]
const BALL: [(u8,[u8;3]); 24] = [
    (43,[58,62,67]),(42,[57,62,66]),(41,[58,62,65]),(40,[58,60,67]),
    (39,[58,63,67]),(38,[58,62,67]),(45,[57,60,63]),(38,[57,60,66]),
    (46,[58,62,65]),(45,[57,60,65]),(43,[58,62,67]),(41,[58,62,65]),
    (39,[58,63,67]),(36,[55,60,63]),(38,[57,62,67]),(38,[57,60,66]),
    (43,[58,62,67]),(42,[57,62,66]),(41,[58,62,65]),(40,[58,60,67]),
    (39,[58,63,67]),(36,[55,60,63]),(38,[57,60,66]),(38,[57,60,66]),
];

#[rustfmt::skip]
const DANCE: &[(u8,u8,u8)] = &[
    (0,67,2),(2,67,1),(3,74,3),(6,72,2),(8,69,2),(10,66,2),
    (12,70,4),(16,69,1),(17,70,1),(18,72,3),(21,67,2),
    (24,75,3),(27,74,1),(28,72,2),(30,70,4),(34,67,2),
    (36,69,2),(38,72,1),(39,75,2),(42,74,2),(44,69,2),(46,66,1),
    (48,70,5),(53,72,1),(54,77,3),(57,76,1),(58,77,2),
    (60,79,3),(63,74,2),(65,72,1),(66,70,4),(70,74,2),
    (72,75,4),(76,74,2),(78,72,3),(81,67,2),(84,69,2),(86,74,2),(88,79,2),(90,78,3),(94,74,1),(95,72,1),
    (96,70,1),(97,69,1),(98,67,1),(99,74,2),(102,72,3),(105,69,1),(106,66,2),
    (108,70,3),(111,74,1),(112,77,2),(114,76,3),(117,72,2),
    (120,75,2),(122,74,1),(123,70,2),(126,72,3),(129,67,2),
    (132,69,2),(134,72,2),(136,66,2),(138,62,2),(142,66,2),
];

pub(super) fn audit() -> Vec<u8> {
    let mut m = Paper::new(72.0, 144.0);
    for (bar, (bass, chord)) in BALL.into_iter().enumerate() {
        let t = bar as f32 * 3.0;
        m.note(Upright, t, bass, 1.12, (0.65, 0.02));
        if bar % 8 == 7 {
            m.note(Piano, t + 1.0, bass + 12, 0.28, (0.56, -0.28));
            continue;
        }
        for (i, key) in chord.into_iter().enumerate() {
            let lag = i as f32 * 0.018;
            m.note(Piano, t + 0.93 + lag, key, 0.36, (0.32, -0.32));
            m.note(Piano, t + 2.06 + lag, key, 0.23, (0.25, 0.28));
        }
        if (8..16).contains(&bar) {
            m.note(Reed, t + 1.5, chord[0], 0.66, (0.37, -0.4));
        } else if bar >= 16 || bar % 2 == 1 {
            m.note(Strings, t, chord[1] - 12, 2.7, (0.39, 0.38));
        }
    }
    for &(slot, key, len) in DANCE {
        let (voice, pan) = if (48..96).contains(&slot) {
            (Strings, 0.14)
        } else {
            (Reed, -0.12)
        };
        m.note(
            voice,
            slot as f32 * 0.5,
            key,
            len as f32 * 0.48,
            (0.62, pan),
        );
    }
    m.reverb(0.23);
    m.master(1.6);
    bake(&mut m)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn leads_leave_breath_and_resolve_across_the_seam() {
        for (line, end) in [(AIR, 96), (DANCE, 144)] {
            assert_eq!(line[0].0, 0);
            let last = line.last().unwrap();
            assert_eq!(last.0 + last.2, end);
            assert_eq!(last.1 + 1, line[0].1);
            for pair in line.windows(2) {
                let (t, k, d) = pair[0];
                assert!(d > 0 && t + d <= pair[1].0);
                assert!(k.abs_diff(pair[1].1) <= 8);
            }
        }
    }
}
