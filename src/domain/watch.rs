use solverforge::prelude::*;

use super::Guard;

/// Points lost for each guard that leaves its post.
pub const WALK_COST: i64 = 2;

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
    let reach = f()
        .for_each(Watch::guards())
        .filter(|g: &Guard| !g.reachable())
        .penalize(HardSoftScore::ONE_HARD)
        .named("One beat away");
    let clash = f()
        .for_each(Watch::guards())
        .join((
            f().for_each(Watch::guards()),
            |a: &Guard, b: &Guard| a.id < b.id && a.collides(b),
        ))
        .penalize(HardSoftScore::ONE_HARD)
        .named("One guard per post");
    let points = f()
        .for_each(Watch::guards())
        .reward(|g: &Guard| HardSoftScore::of_soft(g.points()))
        .named("Post points");
    let walking = f()
        .for_each(Watch::guards())
        .filter(|g: &Guard| g.walks())
        .penalize(HardSoftScore::of_soft(WALK_COST))
        .named("Walking");
    (reach, clash, points, walking)
}
