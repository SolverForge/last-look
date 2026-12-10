solverforge::planning_model! {
    root = "src/domain";

    mod guard;
    mod watch;

    pub use guard::{Guard, FORBIDDEN, NOISES, POSTS, ROOMS, TARGETS};
    pub use watch::Watch;
}
