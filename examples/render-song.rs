//! Render the two scores to WAV files so the soundtrack can be auditioned
//! without the game: `cargo run --release --example render-song /tmp`.
use std::fs;

fn main() {
    let dir = std::env::args().nth(1).unwrap_or_else(|| "/tmp".into());
    let rate = last_look::song::SAMPLE_RATE;
    for track in 0..last_look::song::tracks() {
        let pcm = last_look::song::pcm(track);
        let frames = pcm.len() / 4;
        let mut wav = Vec::with_capacity(44 + pcm.len());
        wav.extend_from_slice(b"RIFF");
        wav.extend_from_slice(&(36 + pcm.len() as u32).to_le_bytes());
        wav.extend_from_slice(b"WAVEfmt ");
        wav.extend_from_slice(&16u32.to_le_bytes());
        wav.extend_from_slice(&1u16.to_le_bytes()); // PCM
        wav.extend_from_slice(&2u16.to_le_bytes()); // stereo
        wav.extend_from_slice(&rate.to_le_bytes());
        wav.extend_from_slice(&(rate * 4).to_le_bytes());
        wav.extend_from_slice(&4u16.to_le_bytes());
        wav.extend_from_slice(&16u16.to_le_bytes());
        wav.extend_from_slice(b"data");
        wav.extend_from_slice(&(pcm.len() as u32).to_le_bytes());
        wav.extend_from_slice(&pcm);
        let path = format!("{dir}/track{track}.wav");
        fs::write(&path, wav).expect("write wav");
        println!(
            "{path}: {} frames, {:.1} s",
            frames,
            frames as f32 / rate as f32
        );
    }
}
