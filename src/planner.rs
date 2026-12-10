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
        let starts = [6, 0, 3];
        let weights = [11, 20, 5, 11, 4, 6, 18, 20];
        let quiet = plan(starts, weights).unwrap();
        let mut heard = weights;
        heard[5] += 100;
        let coin = plan(starts, heard).unwrap();
        assert_eq!((quiet[0], quiet[2]), (7, 1));
        assert_eq!((coin[0], coin[2]), (5, 7));
        println!("quiet={quiet:?}; coin={coin:?}");
    }
}
