use super::Guard;
use solverforge::prelude::*;
#[planning_solution(constraints = "rules", solver_toml = "../../solver.toml")]
pub struct Watch {
    #[planning_entity_collection]
    pub guards: Vec<Guard>,
    #[planning_score]
    pub score: Option<HardSoftScore>,
}
#[solverforge_constraints]
fn rules() -> impl ConstraintSet<Watch, HardSoftScore> {
    let f = || ConstraintFactory::<Watch, HardSoftScore>::new();
    let conflicts = f()
        .for_each(Watch::guards())
        .join((f().for_each(Watch::guards()), |a: &Guard, b: &Guard| {
            a.id < b.id && a.conflict(b)
        }))
        .penalize(HardSoftScore::ONE_HARD)
        .named("Clear passages");
    let visits = f()
        .for_each(Watch::guards())
        .reward(|g: &Guard| HardSoftScore::of_soft(g.value()))
        .named("Timely inspections");
    let overlap = f()
        .for_each(Watch::guards())
        .join((f().for_each(Watch::guards()), |a: &Guard, b: &Guard| {
            a.id < b.id && a.legs().iter().any(|n| b.legs().contains(n))
        }))
        .penalize(HardSoftScore::of_soft(12))
        .named("Spread the watch");
    (conflicts, visits, overlap)
}
