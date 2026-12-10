use std::time::Instant;

use solverforge::{SolverEvent, SolverManager};

use super::domain::{Guard, POSTS, WALK_COST, Watch};

static WATCH: SolverManager<Watch> = SolverManager::new();

/// What the watch can observe: where each guard stands, which posts each post can
/// reach in one beat, and what every post is worth. Cordelia is never part of it.
#[derive(Clone, Copy, Debug)]
pub struct Situation {
    pub starts: [usize; 3],
    pub reach: [u32; POSTS],
    pub values: [i64; POSTS],
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Plan {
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
                reach: self.reach[self.starts[id]],
                values: self.values,
                target: Some(posts[id]),
            })
            .collect()
    }

    /// Score of any plan under the watch's rules, as (hard, soft).
    pub fn evaluate(&self, posts: [usize; 3]) -> (i64, i64) {
        let guards = self.guards(posts);
        let mut hard = guards.iter().filter(|g| !g.reachable()).count() as i64;
        for a in &guards {
            for b in &guards {
                if a.id < b.id && a.collides(b) {
                    hard += 1;
                }
            }
        }
        let soft = guards
            .iter()
            .map(|g| g.points() - if g.walks() { WALK_COST } else { 0 })
            .sum();
        (-hard, soft)
    }
}

/// Solve the next beat of the watch with SolverForge.
pub fn plan(situation: Situation) -> Result<Plan, String> {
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
                    posts[g.id] = g.post();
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
