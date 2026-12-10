use super::domain::{Guard, Watch};
use solverforge::{SolverEvent, SolverManager};
static WATCH: SolverManager<Watch> = SolverManager::new();
/// Only guard endpoints and observed inspection priorities enter the watch model.
pub fn plan(starts: [usize; 3], demand: [i64; 8]) -> Result<Vec<i32>, String> {
    let input = Watch {
        guards: starts
            .into_iter()
            .enumerate()
            .map(|(id, start)| Guard {
                id,
                start,
                demand,
                route: Some(4),
            })
            .collect(),
        score: None,
    };
    let (id, mut events) = WATCH.solve(input).map_err(|e| e.to_string())?;
    let result = loop {
        match events.blocking_recv() {
            Some(SolverEvent::Completed { solution, .. }) => {
                if solution
                    .guards
                    .iter()
                    .any(|a| solution.guards.iter().any(|b| a.id < b.id && a.conflict(b)))
                {
                    break Err("conflicting itinerary".into());
                }
                break Ok(solution
                    .guards
                    .iter()
                    .flat_map(|g| g.legs().map(|x| x as i32))
                    .collect());
            }
            Some(SolverEvent::Failed { error, .. }) => break Err(error.to_string()),
            None | Some(SolverEvent::Cancelled { .. }) => break Err("watch stopped".into()),
            _ => {}
        }
    };
    WATCH.delete(id).map_err(|e| e.to_string())?;
    result
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn coin_redistributes_watch() {
        let s = [0, 2, 5];
        let d = [1, 12, 1, 16, 2, 1, 11, 1];
        let quiet = plan(s, d).unwrap();
        let mut heard = d;
        heard[7] = 100;
        let noisy = plan(s, heard).unwrap();
        println!("quiet={quiet:?} heard={noisy:?}");
        assert!(noisy.iter().step_by(2).any(|&v| v == 7));
        assert_ne!(quiet, noisy);
    }
}
