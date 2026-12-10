use solverforge::prelude::*;

use super::Guard;

/// How the watch scores a plan: two hard rules and four priorities.
///
/// Hard: stay reachable, and never crowd a post.
/// Soft, in the order a player can say them: the watch checks the rooms that
/// have gone stale the longest, answers a coin with whoever is closest, keeps
/// every stop within two hops, and walks as little as it can.
#[solverforge_constraints]
fn rules() -> impl ConstraintSet<Watch, HardSoftScore> {
    let f = || ConstraintFactory::<Watch, HardSoftScore>::new();
    let reach = f()
        .for_each(Watch::guards())
        .filter(|g: &Guard| !g.legal1())
        .penalize(HardSoftScore::ONE_HARD)
        .named("One beat away");
    let linked = f()
        .for_each(Watch::guards())
        .filter(|g: &Guard| !g.legal2())
        .penalize(HardSoftScore::ONE_HARD)
        .named("Stops must link up");
    let clash = f()
        .for_each(Watch::guards())
        .join((
            f().for_each(Watch::guards()),
            |a: &Guard, b: &Guard| a.id < b.id && a.collides(b),
        ))
        .penalize(HardSoftScore::ONE_HARD)
        .named("One guard per post");
    let walking = f()
        .for_each(Watch::guards())
        .penalize(|g: &Guard| HardSoftScore::of_soft(g.walk1[g.t1()]))
        .named("Walking");
    let noise = f()
        .for_each(Watch::guards())
        .reward(|g: &Guard| HardSoftScore::of_soft(g.noise_pay[g.t1()]))
        .named("Coin noise");
    let stale = f()
        .for_each(Watch::guards())
        .reward(|g: &Guard| HardSoftScore::of_soft(g.check1[g.rooms[g.t1()] as usize]))
        .named("Rooms gone stale");
    let once = f()
        .for_each(Watch::guards())
        .join((
            f().for_each(Watch::guards()),
            |a: &Guard, b: &Guard| {
                a.id < b.id && a.rooms[a.t1()] == b.rooms[b.t1()]
            },
        ))
        .penalize(|a: &Guard, _b: &Guard| {
            HardSoftScore::of_soft(a.check1[a.rooms[a.t1()] as usize])
        })
        .named("One check per room");
    let onwards = f()
        .for_each(Watch::guards())
        .reward(|g: &Guard| HardSoftScore::of_soft(g.after[g.t1()][g.t2()]))
        .named("Then the next stalest room");
    (reach, linked, clash, walking, noise, stale, once, onwards)
}

/// The watch of the Glass Wing: three guards, planned together every beat.
#[planning_solution(constraints = "rules", solver_toml = "../../solver.toml")]
pub struct Watch {
    #[planning_entity_collection]
    pub guards: Vec<Guard>,
    #[planning_score]
    pub score: Option<HardSoftScore>,
}
