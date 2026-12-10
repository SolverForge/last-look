use solverforge::prelude::*;

/// Checkpoints on the gallery floor plan.
pub const POSTS: usize = 9;
/// Slots for coins the watch has heard. They exist only while the noise lasts.
pub const NOISES: usize = 3;
/// Everything a guard can be sent to this beat: `0..POSTS` are checkpoints,
/// `POSTS..TARGETS` are noise slots.
pub const TARGETS: usize = POSTS + NOISES;
/// Rooms of the gallery. Checking a room pays its staleness times its weight.
pub const ROOMS: usize = 4;
/// Walk cost beyond this, or a reward below minus it, means "not on the table".
pub const FORBIDDEN: i64 = 1_000_000_000;

/// One guard of the night watch. The planner chooses its next two stops; the
/// first is walked now, the second is the commitment shown in its footprints.
///
/// All tables are what the watch observed when the beat started: they are the
/// solver's entire view of the world. Cordelia is not in any of them.
#[planning_entity]
pub struct Guard {
    #[planning_id]
    pub id: usize,
    /// Checkpoint the guard was at when the beat started.
    pub start: usize,
    /// Walk cost of heading to each target now, in hops of about 240 px.
    /// `FORBIDDEN` when the guard cannot get there in time or never heard the noise.
    pub walk1: [i64; TARGETS],
    /// Points for investigating each noise slot. Zero on checkpoints.
    pub noise_pay: [i64; TARGETS],
    /// Points for stepping into each room now: staleness times weight.
    pub check1: [i64; ROOMS],
    /// Points for the stop after that: `[t1][t2]` bundles the second room's
    /// staleness and the walk between the two stops. `FORBIDDEN` when the stops
    /// do not link up, or `t2` is a noise slot.
    pub after: [[i64; TARGETS]; TARGETS],
    /// Room of each target.
    pub rooms: [u8; TARGETS],
    #[planning_variable(countable_range = "0..12", allows_unassigned = false)]
    pub next1: Option<usize>,
    #[planning_variable(countable_range = "0..12", allows_unassigned = false)]
    pub next2: Option<usize>,
}

impl Guard {
    pub fn t1(&self) -> usize {
        self.next1.unwrap_or(self.start)
    }

    pub fn t2(&self) -> usize {
        self.next2.unwrap_or(self.t1())
    }

    pub fn legal1(&self) -> bool {
        self.walk1[self.t1()] < FORBIDDEN
    }

    pub fn legal2(&self) -> bool {
        self.after[self.t1()][self.t2()] > -FORBIDDEN
    }

    /// Two guards may neither share a target nor swap posts through each other.
    pub fn collides(&self, other: &Self) -> bool {
        self.t1() == other.t1()
            || (self.t1() == other.start
                && other.t1() == self.start
                && self.t1() != self.start
                && other.t1() != other.start)
    }
}
