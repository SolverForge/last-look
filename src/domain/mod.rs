solverforge::planning_model! {
 root = "src/domain";
 mod guard;
 mod watch;
 pub use guard::Guard;
 pub use watch::Watch;
}
