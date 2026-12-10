use std::sync::mpsc::{Receiver, TryRecvError, channel};

use godot::prelude::*;

use crate::domain::{ROOMS, TARGETS};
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
    walk1: &PackedInt32Array,
    noise_pay: &PackedInt32Array,
    check1: &PackedInt32Array,
    after: &PackedInt32Array,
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
    let after = flat(after, TARGETS * TARGETS)?;
    let mut s = Situation {
        starts: [0; 3],
        walk1: [[0; TARGETS]; 3],
        noise_pay: [[0; TARGETS]; 3],
        check1: [0; ROOMS],
        after: [[0; TARGETS]; TARGETS],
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
    for t1 in 0..TARGETS {
        s.after[t1] = take(&after[t1 * TARGETS..][..TARGETS], TARGETS)?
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
        after: PackedInt32Array,
        rooms: PackedInt32Array,
    ) -> bool {
        let Some(s) = (self.rx.is_none())
            .then(|| situation(&starts, &walk1, &noise_pay, &check1, &after, &rooms))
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

    /// `[a now, b now, c now, a then, b then, c then, soft score, moves evaluated, microseconds]`
    /// once solved, else empty.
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
                            p.routes[0][0] as i32,
                            p.routes[1][0] as i32,
                            p.routes[2][0] as i32,
                            p.routes[0][1] as i32,
                            p.routes[1][1] as i32,
                            p.routes[2][1] as i32,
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
    #[allow(clippy::too_many_arguments)]
    fn evaluate(
        &self,
        starts: PackedInt32Array,
        walk1: PackedInt32Array,
        noise_pay: PackedInt32Array,
        check1: PackedInt32Array,
        after: PackedInt32Array,
        rooms: PackedInt32Array,
        routes: PackedInt32Array,
    ) -> PackedInt32Array {
        let Some(s) = situation(&starts, &walk1, &noise_pay, &check1, &after, &rooms) else {
            return PackedInt32Array::new();
        };
        let mut plan = [[0; 2]; 3];
        for (g, route) in plan.iter_mut().enumerate() {
            for (stop, &v) in route
                .iter_mut()
                .zip(routes.as_slice().iter().skip(g * 2).take(2))
            {
                *stop = usize::try_from(v).unwrap_or(0).min(TARGETS - 1);
            }
        }
        let (hard, soft) = s.evaluate(plan);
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
