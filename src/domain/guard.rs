use solverforge::prelude::*;
#[planning_entity]
pub struct Guard {
    #[planning_id]
    pub id: usize,
    pub start: usize,
    pub demand: [i64; 8],
    #[planning_variable(countable_range = "0..9", allows_unassigned = false)]
    pub route: Option<usize>,
}
impl Guard {
    pub fn legs(&self) -> [usize; 2] {
        let r = self.route.unwrap_or(4);
        let a = (self.start + r / 3 + 7) % 8;
        [a, (a + r % 3 + 7) % 8]
    }
    pub fn value(&self) -> i64 {
        let [a, b] = self.legs();
        self.demand[a] * 3 + if a == b { 0 } else { self.demand[b] }
            - if a == self.start { 9 } else { 0 }
    }
    pub fn conflict(&self, other: &Self) -> bool {
        let [a, b] = self.legs();
        let [c, d] = other.legs();
        a == c || b == d || (a == other.start && c == self.start) || (b == c && a == d)
    }
}
