use std::time::Instant;

use solverforge::{SolverEvent, SolverManager};

use super::domain::{FORBIDDEN, Guard, ROOMS, TARGETS, Watch};

static WATCH: SolverManager<Watch> = SolverManager::new();

/// One solve at a time on the shared manager; tests that drive it directly
/// take the same lock.
pub static WATCH_LOCK: std::sync::Mutex<()> = std::sync::Mutex::new(());

/// What the watch can observe when a beat starts: where each guard stands, what
/// every destination costs to reach, which rooms have gone stale, and what any
/// coin noises are worth. Cordelia is never part of it.
#[derive(Clone, Debug)]
pub struct Situation {
    pub starts: [usize; 3],
    pub walk1: [[i64; TARGETS]; 3],
    pub noise_pay: [[i64; TARGETS]; 3],
    pub check1: [i64; ROOMS],
    pub rooms: [u8; TARGETS],
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Plan {
    /// The checkpoint or noise slot each guard walks to this beat.
    pub posts: [usize; 3],
    pub hard: i64,
    pub soft: i64,
    pub moves_evaluated: u64,
    pub micros: u64,
}

impl Situation {
    fn guards(&self, posts: [usize; 3]) -> Vec<Guard> {
        (0..3)
            .map(|id| Guard {
                id,
                start: self.starts[id],
                walk1: self.walk1[id],
                noise_pay: self.noise_pay[id],
                check1: self.check1,
                rooms: self.rooms,
                next1: Some(posts[id]),
            })
            .collect()
    }

    /// Score of any plan under the watch's rules, as (hard, soft). This is the
    /// exact mirror of the constraint set; the oracle tests keep them equal.
    pub fn evaluate(&self, posts: [usize; 3]) -> (i64, i64) {
        let guards = self.guards(posts);
        let mut hard = guards.iter().filter(|g| !g.legal1()).count() as i64;
        let mut soft = 0;
        for g in &guards {
            soft += g.noise_pay[g.t1()] - g.walk1[g.t1()] + g.check1[g.rooms[g.t1()] as usize];
        }
        for a in &guards {
            for b in &guards {
                if a.id < b.id {
                    if a.collides(b) {
                        hard += 1;
                    }
                    if a.rooms[a.t1()] == b.rooms[b.t1()] {
                        soft -= a.check1[a.rooms[a.t1()] as usize];
                    }
                }
            }
        }
        (-hard, soft)
    }

    /// Targets the watch would even consider for guard `g`.
    pub fn legal_routes(&self, g: usize) -> Vec<usize> {
        (0..TARGETS)
            .filter(|t| self.walk1[g][*t] < FORBIDDEN)
            .collect()
    }
}

/// Solve the next beat of the watch with SolverForge.
pub fn plan(situation: Situation) -> Result<Plan, String> {
    let _guard = WATCH_LOCK.lock().unwrap_or_else(|e| e.into_inner());
    let started = Instant::now();
    let input = Watch {
        guards: situation.guards(situation.starts),
        score: None,
    };
    let (id, mut events) = WATCH.solve(input).map_err(|e| e.to_string())?;
    let result = loop {
        match events.blocking_recv() {
            Some(SolverEvent::Completed { solution, metadata }) => {
                let Some(score) = solution.score else {
                    break Err("unscored plan".to_string());
                };
                let mut posts = [0; 3];
                for g in &solution.guards {
                    posts[g.id] = g.t1();
                }
                break Ok(Plan {
                    posts,
                    hard: score.hard(),
                    soft: score.soft(),
                    moves_evaluated: metadata.telemetry.moves_evaluated,
                    micros: started.elapsed().as_micros() as u64,
                });
            }
            Some(SolverEvent::Failed { error, .. }) => break Err(error.to_string()),
            None | Some(SolverEvent::Cancelled { .. }) => break Err("watch stopped".into()),
            _ => {}
        }
    };
    WATCH.delete(id).map_err(|e| e.to_string())?;
    let plan = result?;
    if plan.hard < 0 {
        return Err("no legal plan".into());
    }
    Ok(plan)
}

#[cfg(test)]
mod tests;
