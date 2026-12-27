use std::sync::mpsc::{Receiver, TryRecvError, channel};

use godot::prelude::*;

use crate::domain::{ROOMS, TARGETS};
use crate::geometry::Vec2;
use crate::planner::{self, Plan, Situation};
use crate::song;

struct LastLook;

#[gdextension]
unsafe impl ExtensionLibrary for LastLook {}

/// Godot face of the night watch: solves off the main thread, never blocks a frame.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
struct NightWatch {
    rx: Option<Receiver<Result<Plan, String>>>,
    worker: Option<std::thread::JoinHandle<()>>,
}

impl Drop for NightWatch {
    fn drop(&mut self) {
        // Godot may unload the native library immediately after releasing this watch.
        if let Some(worker) = self.worker.take() {
            let _ = worker.join();
        }
    }
}

fn situation(
    starts: &PackedInt32Array,
    walk1: &PackedInt32Array,
    noise_pay: &PackedInt32Array,
    check1: &PackedInt32Array,
    rooms: &PackedInt32Array,
) -> Option<Situation> {
    let flat = |v: &PackedInt32Array, n: usize| -> Option<Vec<i64>> {
        if v.len() != n {
            return None;
        }
        Some(v.as_slice().iter().map(|&x| i64::from(x)).collect())
    };
    let take = |v: &[i64], n: usize| -> Option<Vec<i64>> {
        if v.len() == n { Some(v.to_vec()) } else { None }
    };
    let walk1 = flat(walk1, 3 * TARGETS)?;
    let noise_pay = flat(noise_pay, 3 * TARGETS)?;
    let mut s = Situation {
        starts: [0; 3],
        walk1: [[0; TARGETS]; 3],
        noise_pay: [[0; TARGETS]; 3],
        check1: [0; ROOMS],
        rooms: [0; TARGETS],
    };
    if starts.len() != 3 || check1.len() != ROOMS || rooms.len() != TARGETS {
        return None;
    }
    for (i, &v) in starts.as_slice().iter().enumerate() {
        s.starts[i] = usize::try_from(v).ok().filter(|&p| p < TARGETS)?;
    }
    for (i, &v) in rooms.as_slice().iter().enumerate() {
        s.rooms[i] = u8::try_from(v).ok().filter(|&r| (r as usize) < ROOMS)?;
    }
    for (i, &v) in check1.as_slice().iter().enumerate() {
        s.check1[i] = i64::from(v);
    }
    for g in 0..3 {
        s.walk1[g] = take(&walk1[g * TARGETS..][..TARGETS], TARGETS)?
            .try_into()
            .ok()?;
        s.noise_pay[g] = take(&noise_pay.as_slice()[g * TARGETS..][..TARGETS], TARGETS)?
            .try_into()
            .ok()?;
    }
    Some(s)
}

#[godot_api]
impl NightWatch {
    /// Start solving the next beat. Returns false while a solve is in flight or the input is malformed.
    #[func]
    fn request(
        &mut self,
        starts: PackedInt32Array,
        walk1: PackedInt32Array,
        noise_pay: PackedInt32Array,
        check1: PackedInt32Array,
        rooms: PackedInt32Array,
    ) -> bool {
        let Some(s) = (self.rx.is_none())
            .then(|| situation(&starts, &walk1, &noise_pay, &check1, &rooms))
            .flatten()
        else {
            return false;
        };
        let (tx, rx) = channel();
        self.rx = Some(rx);
        if let Some(previous) = self.worker.take() {
            let _ = previous.join();
        }
        self.worker = Some(std::thread::spawn(move || {
            let _ = tx.send(planner::plan(s));
        }));
        true
    }

    /// `[a, b, c, soft score, moves evaluated, microseconds]` once solved, else empty.
    #[func]
    fn poll(&mut self) -> PackedInt32Array {
        let Some(rx) = &self.rx else {
            return PackedInt32Array::new();
        };
        match rx.try_recv() {
            Ok(result) => {
                self.rx = None;
                match result {
                    Ok(p) => PackedInt32Array::from(
                        [
                            p.posts[0] as i32,
                            p.posts[1] as i32,
                            p.posts[2] as i32,
                            p.soft as i32,
                            p.moves_evaluated.min(i32::MAX as u64) as i32,
                            p.micros.min(i32::MAX as u64) as i32,
                        ]
                        .as_slice(),
                    ),
                    Err(e) => {
                        godot_error!("watch: {e}");
                        PackedInt32Array::new()
                    }
                }
            }
            Err(TryRecvError::Disconnected) => {
                self.rx = None;
                PackedInt32Array::new()
            }
            Err(TryRecvError::Empty) => PackedInt32Array::new(),
        }
    }

    /// `[hard, soft]` of any plan under the same rules SolverForge optimises.
    #[func]
    fn evaluate(
        &self,
        starts: PackedInt32Array,
        walk1: PackedInt32Array,
        noise_pay: PackedInt32Array,
        check1: PackedInt32Array,
        rooms: PackedInt32Array,
        posts: PackedInt32Array,
    ) -> PackedInt32Array {
        let Some(s) = situation(&starts, &walk1, &noise_pay, &check1, &rooms) else {
            return PackedInt32Array::new();
        };
        let mut plan = [0; 3];
        for (slot, &v) in plan.iter_mut().zip(posts.as_slice().iter().take(3)) {
            *slot = usize::try_from(v).unwrap_or(0).min(TARGETS - 1);
        }
        let (hard, soft) = s.evaluate(plan);
        PackedInt32Array::from([hard as i32, soft as i32].as_slice())
    }

    /// How many looped scores the game ships.
    #[func]
    fn song_tracks(&self) -> i32 {
        song::tracks() as i32
    }

    /// Track `which` of the looped soundtrack: interleaved 16-bit little-endian
    /// stereo PCM. Track 0 is the lobby; jobs use tracks 1 through 3.
    #[func]
    fn song_pcm(&self, which: i32) -> PackedByteArray {
        PackedByteArray::from(song::pcm(which.max(0) as usize).as_slice())
    }

    /// Sample rate of `song_pcm`.
    #[func]
    fn song_rate(&self) -> i32 {
        song::SAMPLE_RATE as i32
    }

    /// Directional sight test shared with Grim Delver's stealth model.
    #[func]
    fn in_cone(
        &self,
        eye: Vector2,
        face: Vector2,
        target: Vector2,
        reach: f32,
        cos_half: f32,
    ) -> bool {
        let v = Vec2::new(target.x - eye.x, target.y - eye.y);
        v.length() <= reach
            && v.normalized().dot(Vec2::new(face.x, face.y).normalized()) >= cos_half
    }
}
