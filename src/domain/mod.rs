solverforge::planning_model! {
    root = "src/domain";

    mod guard;
    mod watch;

    pub use guard::{Guard, POSTS};
    pub use watch::{Watch, WALK_COST};
}
