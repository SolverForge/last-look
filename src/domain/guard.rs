use solverforge::prelude::*;

/// Number of posts on the gallery floor plan.
pub const POSTS: usize = 9;

/// One guard of the night watch. The planner chooses the post it stands at next beat.
#[planning_entity]
pub struct Guard {
    #[planning_id]
    pub id: usize,
    /// Post the guard stands at when the beat starts.
    pub start: usize,
    /// Bit `p` is set when post `p` is reachable within one beat (including staying).
    pub reach: u32,
    /// Points for standing at each post next beat, as observed by the watch.
    pub values: [i64; POSTS],
    #[planning_variable(countable_range = "0..9", allows_unassigned = false)]
    pub target: Option<usize>,
}

impl Guard {
    pub fn post(&self) -> usize {
        self.target.unwrap_or(self.start)
    }

    pub fn reachable(&self) -> bool {
        self.reach & (1 << self.post()) != 0
    }

    pub fn walks(&self) -> bool {
        self.post() != self.start
    }

    /// Points this guard earns where it stands.
    pub fn points(&self) -> i64 {
        self.values[self.post()]
    }

    /// Two guards may neither share a post nor swap posts through each other.
    pub fn collides(&self, other: &Self) -> bool {
        self.post() == other.post()
            || (self.walks() && self.post() == other.start && other.post() == self.start)
    }
}
