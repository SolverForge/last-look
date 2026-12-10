use std::sync::mpsc::{Receiver, TryRecvError, channel};

use godot::prelude::*;

use crate::domain::POSTS;
use crate::geometry::Vec2;
use crate::planner::{self, Plan, Situation};

struct LastLook;

#[gdextension]
unsafe impl ExtensionLibrary for LastLook {}

/// Godot face of the night watch: solves off the main thread, never blocks a frame.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
struct NightWatch {
    rx: Option<Receiver<Result<Plan, String>>>,
}

fn situation(
    starts: &PackedInt32Array,
    reach: &PackedInt32Array,
    values: &PackedInt32Array,
) -> Option<Situation> {
    if starts.len() != 3 || reach.len() != POSTS || values.len() != POSTS {
        return None;
    }
    let mut s = Situation {
        starts: [0; 3],
        reach: [0; POSTS],
        values: [0; POSTS],
    };
    for (i, &v) in starts.as_slice().iter().enumerate() {
        s.starts[i] = usize::try_from(v).ok().filter(|&p| p < POSTS)?;
    }
    for (i, &v) in reach.as_slice().iter().enumerate() {
        s.reach[i] = u32::try_from(v).ok()?;
    }
    for (i, &v) in values.as_slice().iter().enumerate() {
        s.values[i] = i64::from(v);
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
        reach: PackedInt32Array,
        values: PackedInt32Array,
    ) -> bool {
        let Some(s) = (self.rx.is_none())
            .then(|| situation(&starts, &reach, &values))
            .flatten()
        else {
            return false;
        };
        let (tx, rx) = channel();
        self.rx = Some(rx);
        std::thread::spawn(move || {
            let _ = tx.send(planner::plan(s));
        });
        true
    }

    /// `[post A, post B, post C, soft score, moves evaluated, microseconds]` once solved, else empty.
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
        reach: PackedInt32Array,
        values: PackedInt32Array,
        posts: PackedInt32Array,
    ) -> PackedInt32Array {
        let Some(s) = situation(&starts, &reach, &values) else {
            return PackedInt32Array::new();
        };
        let mut p = [0; 3];
        for (i, &v) in posts.as_slice().iter().take(3).enumerate() {
            p[i] = usize::try_from(v).unwrap_or(0).min(POSTS - 1);
        }
        let (hard, soft) = s.evaluate(p);
        PackedInt32Array::from([hard as i32, soft as i32].as_slice())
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
