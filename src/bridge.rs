use crate::{geometry::Vec2, planner};
use godot::prelude::*;
use std::sync::mpsc::{Receiver, TryRecvError, channel};
struct LastLook;
#[gdextension]
unsafe impl ExtensionLibrary for LastLook {}
#[derive(GodotClass)]
#[class(base=RefCounted,init)]
struct NightWatch {
    rx: Option<Receiver<Result<Vec<i32>, String>>>,
}
#[godot_api]
impl NightWatch {
    #[func]
    fn request(&mut self, starts: PackedInt32Array, weights: PackedInt32Array) -> bool {
        if self.rx.is_some() || starts.len() != 3 || weights.len() != 8 {
            return false;
        }
        let mut s = [0; 3];
        let mut d = [0; 8];
        for (i, &v) in starts.as_slice().iter().enumerate() {
            if !(0..8).contains(&v) {
                return false;
            }
            s[i] = v as usize
        }
        for (i, &v) in weights.as_slice().iter().enumerate() {
            d[i] = i64::from(v)
        }
        let (tx, rx) = channel();
        self.rx = Some(rx);
        std::thread::spawn(move || {
            let _ = tx.send(planner::plan(s, d));
        });
        true
    }
    #[func]
    fn poll(&mut self) -> PackedInt32Array {
        if let Some(rx) = &self.rx {
            match rx.try_recv() {
                Ok(r) => {
                    self.rx = None;
                    match r {
                        Ok(p) => return PackedInt32Array::from(p.as_slice()),
                        Err(e) => godot_error!("watch: {e}"),
                    }
                }
                Err(TryRecvError::Disconnected) => self.rx = None,
                Err(TryRecvError::Empty) => {}
            }
        }
        PackedInt32Array::new()
    }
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
