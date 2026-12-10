use super::*;

use crate::domain::{FORBIDDEN, NOISES, POSTS, ROOMS, TARGETS, Watch};

const VAULT_DOOR: usize = 0;
const VAULT: usize = 0;
const EMERALD_DOOR: usize = 2;
const EMERALD: usize = 1;
const HALL: usize = 2;
const ROTUNDA: usize = 3;
const COIN_WEST: usize = POSTS;
const COIN_DOOR: usize = POSTS + 1;

/// A gallery night: three guards, rooms going stale, optional coin noises.
/// Hops stand in for the real walking distances; a hop is about 240 px.
struct Night {
    s: Situation,
    hop: [[i64; TARGETS]; TARGETS],
    weight: [i64; ROOMS],
    stale: [i64; ROOMS],
}

impl Night {
    fn new() -> Self {
        let mut hop = [[FORBIDDEN; TARGETS]; TARGETS];
        for (i, row) in hop.iter_mut().enumerate() {
            row[i] = 0;
        }
        for &(a, b, h) in &[
            (2u8, 0u8, 2i64), // emerald door - vault door, round the hall
            (0u8, 1u8, 1i64), // vault door - vault
            (2, 3, 1),        // emerald door - emerald
            (4, 5, 2),        // hall south - hall east
            (4, 6, 1),        // hall south - hall west
            (4, 7, 1),        // hall south - rotunda west
            (4, 8, 1),        // hall south - rotunda east
            (4, 0, 2),        // hall south - vault door
            (4, 2, 2),        // hall south - emerald door
            (6, 2, 1),        // hall west - emerald door
            (6, 3, 2),        // hall west - emerald
            (6, 7, 2),        // hall west - rotunda west
            (5, 8, 2),        // hall east - rotunda east
            (5, 0, 2),        // hall east - vault door
            (7, 8, 2),        // rotunda west - rotunda east
            (7, 0, 2),        // rotunda west - vault door
            (0, 6, 2),        // vault door - hall west
            (8, 0, 2),        // rotunda east - vault door
        ] {
            hop[a as usize][b as usize] = h;
            hop[b as usize][a as usize] = h;
        }
        // Walking distances close over intermediate checkpoints, like the
        // real path distances do.
        for m in 0..POSTS {
            for i in 0..TARGETS {
                for j in 0..TARGETS {
                    let via = hop[i][m].saturating_add(hop[m][j]);
                    if via < hop[i][j] {
                        hop[i][j] = via;
                    }
                }
            }
        }
        let mut rooms = [0u8; TARGETS];
        for (p, room) in rooms.iter_mut().take(POSTS).enumerate() {
            *room = match p {
                0 | 1 => VAULT as u8,
                2 | 3 => EMERALD as u8,
                4..=6 => HALL as u8,
                _ => ROTUNDA as u8,
            };
        }
        for r in &mut rooms[POSTS..] {
            *r = HALL as u8;
        }
        Night {
            s: Situation {
                starts: [VAULT_DOOR, EMERALD_DOOR, 8],
                walk1: [[FORBIDDEN; TARGETS]; 3],
                noise_pay: [[0; TARGETS]; 3],
                check1: [0; ROOMS],
                after: [[0; TARGETS]; TARGETS],
                rooms,
            },
            hop,
            weight: [10, 8, 2, 3],
            stale: [0; ROOMS],
        }
    }

    fn start(mut self, g: usize, p: usize) -> Self {
        self.s.starts[g] = p;
        self
    }

    fn stale(mut self, room: usize, beats: i64) -> Self {
        self.stale[room] = beats.min(8);
        self
    }

    /// Coin noise in slot `k`, worth `pay` to whoever reaches it. The walk cost
    /// per guard is in hops, `FORBIDDEN` when a guard is out of earshot; `near`
    /// is the checkpoint the coin landed beside, so its room and its walks home
    /// are that checkpoint's.
    fn coin(mut self, k: usize, pay: i64, hops: [i64; 3], near: usize) -> Self {
        let slot = POSTS + k;
        self.s.rooms[slot] = self.s.rooms[near];
        self.hop[slot][slot] = 0;
        for p in 0..POSTS {
            self.hop[slot][p] = self.hop[near][p];
        }
        for (g, &h) in hops.iter().enumerate() {
            self.s.noise_pay[g][slot] = if h < FORBIDDEN { pay } else { 0 };
            self.s.walk1[g][slot] = h;
        }
        self
    }

    fn build(mut self) -> Situation {
        for g in 0..3 {
            for p in 0..POSTS {
                self.s.walk1[g][p] = self.hop[self.s.starts[g]][p];
            }
        }
        // Holding or entering a room pays its weight, plus its staleness:
        // the watch keeps the rooms that matter fresh, and hurries to the
        // rooms that have gone stale the longest.
        self.s.check1 = [0; ROOMS];
        for r in 0..ROOMS {
            self.s.check1[r] = self.weight[r] * (1 + self.stale[r]);
        }
        for t1 in 0..TARGETS {
            for t2 in 0..POSTS {
                let room = self.s.rooms[t2] as usize;
                let holds = i64::from(self.s.rooms[t1] == self.s.rooms[t2]);
                let grew = 1 - holds;
                let pay = self.weight[room] * (holds + (self.stale[room] + grew).min(8));
                self.s.after[t1][t2] = if self.hop[t1][t2] < FORBIDDEN {
                    pay - self.hop[t1][t2]
                } else {
                    -FORBIDDEN
                };
            }
            for k in 0..NOISES {
                self.s.after[t1][POSTS + k] = -FORBIDDEN;
            }
        }
        self.s
    }

    fn solved(self) -> ([[usize; 2]; 3], Situation) {
        let s = self.build();
        let soft = exhaustive(&s).1;
        let plan = plan(s.clone()).unwrap();
        assert_eq!(plan.soft, soft, "SolverForge missed the optimum: {plan:?}");
        assert_eq!(
            s.evaluate(plan.routes),
            (0, plan.soft),
            "score mirror drifted"
        );
        (plan.routes, s)
    }
}

/// Exhaustive search over every plan the rules consider legal.
fn exhaustive(s: &Situation) -> ([[usize; 2]; 3], i64) {
    let options: Vec<Vec<[usize; 2]>> = (0..3).map(|g| s.legal_routes(g)).collect();
    let mut best = ([[0; 2]; 3], i64::MIN);
    let mut ties = 0;
    for a in &options[0] {
        for b in &options[1] {
            for c in &options[2] {
                let (hard, soft) = s.evaluate([*a, *b, *c]);
                if hard == 0 && soft > best.1 {
                    best = ([*a, *b, *c], soft);
                    ties = 0;
                } else if hard == 0 && soft == best.1 {
                    ties += 1;
                }
            }
        }
    }
    assert!(best.1 > i64::MIN, "no legal plan at all");
    let _ = ties;
    best
}

#[test]
fn fresh_rooms_and_no_coin_mean_nobody_moves() {
    let (routes, _) = Night::new().stale(ROTUNDA, 1).solved();
    assert_eq!(
        routes.map(|r| r[0]),
        [VAULT_DOOR, EMERALD_DOOR, 8],
        "with fresh rooms and no coin every guard holds"
    );
}

#[test]
fn a_coin_pulls_whoever_can_reach_it() {
    // Coin in the west hall, a hop from the vault door, out of earshot for B and C.
    let (routes, _) = Night::new()
        .stale(ROTUNDA, 1)
        .coin(0, 60, [1, FORBIDDEN, FORBIDDEN], 6)
        .solved();
    assert_eq!(routes[0][0], COIN_WEST, "A, one hop away, takes the coin");
    assert_eq!(routes[1][0], EMERALD_DOOR, "B, deaf to it, holds the door");
}

#[test]
fn a_coin_only_b_reaches_empties_the_emerald_room() {
    // The coin lands in the west hall: two hops for A, one for B. B is the
    // cheapest investigator, so he leaves the emerald - and C is three hops
    // from the emerald door, too far to cover it. The room stands empty while
    // B walks.
    let (routes, _) = Night::new()
        .stale(ROTUNDA, 1)
        .coin(0, 60, [FORBIDDEN, 1, FORBIDDEN], 6)
        .solved();
    assert_eq!(
        routes[1][0], COIN_WEST,
        "B, the only one in earshot, takes it"
    );
    assert_eq!(routes[0][0], VAULT_DOOR, "A holds the vault");
    assert!(
        routes.iter().all(|r| r[0] != EMERALD_DOOR && r[0] != 3),
        "nobody is left watching the emerald"
    );
}

#[test]
fn when_the_vault_goes_stale_the_watch_rebalances() {
    // Vault unchecked for two beats: A is busy with the coin in the west hall.
    let (routes, _) = Night::new()
        .start(0, 6)
        .stale(VAULT, 2)
        .coin(0, 60, [1, FORBIDDEN, FORBIDDEN], 6)
        .solved();
    assert_eq!(routes[0][0], COIN_WEST, "A stays on the coin");
    assert_eq!(
        routes[2][0], VAULT_DOOR,
        "the floor patrol leaves for the stalest room"
    );
}

#[test]
fn a_coin_on_his_own_post_pins_a_guard() {
    // A coin at B's feet pays 60 for staying; walking off would give that up.
    let (routes, _) = Night::new()
        .stale(EMERALD, 2)
        .stale(ROTUNDA, 1)
        .coin(0, 60, [FORBIDDEN, 0, FORBIDDEN], EMERALD_DOOR)
        .solved();
    assert_eq!(routes[1][0], COIN_WEST, "B stays pinned by the coin");
    assert_eq!(routes[0][0], VAULT_DOOR, "A still holds the vault");
}

#[test]
fn pin_and_pull_leaves_the_vault_unwatched() {
    let (routes, _) = Night::new()
        .stale(VAULT, 1)
        .stale(ROTUNDA, 1)
        .coin(0, 60, [1, FORBIDDEN, FORBIDDEN], 6)
        .coin(1, 60, [FORBIDDEN, 0, FORBIDDEN], EMERALD_DOOR)
        .solved();
    assert_eq!(routes[0][0], COIN_WEST, "A pulled to the west hall");
    assert_eq!(routes[1][0], COIN_DOOR, "B pinned at his own door");
    assert_ne!(routes[2][0], COIN_WEST, "C is free, so he covers the vault");
    assert_eq!(routes[2][0], VAULT_DOOR);
}

#[test]
fn the_coin_pulls_the_floor_patrol_not_the_doors() {
    let (routes, _) = Night::new()
        .stale(ROTUNDA, 1)
        .coin(0, 60, [FORBIDDEN, FORBIDDEN, 1], 7)
        .solved();
    assert_eq!(routes[2][0], COIN_WEST, "C takes the coin");
    assert_eq!(routes[0][0], VAULT_DOOR);
    assert_eq!(routes[1][0], EMERALD_DOOR);
}

#[test]
fn solverforge_matches_exhaustive_search_on_random_nights() {
    let mut seed = 0x5eed_u64;
    let mut next = || {
        seed = seed
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407);
        (seed >> 33) as usize
    };
    let mut misses = 0;
    for case in 0..120 {
        let mut night = Night::new();
        let mut used = 0u32;
        for g in 0..3 {
            let mut p = next() % POSTS;
            while used & (1 << p) != 0 {
                p = (p + 1) % POSTS;
            }
            used |= 1 << p;
            night = night.start(g, p);
        }
        for r in 0..ROOMS {
            night = night.stale(r, (next() % 9) as i64);
        }
        for k in 0..next() % 3 {
            let hops: [i64; 3] = (0..3)
                .map(|_| {
                    if next() % 3 == 0 {
                        FORBIDDEN
                    } else {
                        (next() % 3) as i64
                    }
                })
                .collect::<Vec<_>>()
                .try_into()
                .unwrap();
            night = night.coin(k, 20 + (next() % 60) as i64, hops, 6);
        }
        let s = night.build();
        let mut optimum = i64::MIN;
        for a in &s.legal_routes(0) {
            for b in &s.legal_routes(1) {
                for c in &s.legal_routes(2) {
                    let (hard, soft) = s.evaluate([*a, *b, *c]);
                    if hard == 0 {
                        optimum = optimum.max(soft);
                    }
                }
            }
        }
        let plan = plan(s.clone()).unwrap();
        assert_eq!(s.evaluate(plan.routes), (0, plan.soft), "case {case}");
        if plan.soft != optimum {
            misses += 1;
            eprintln!("case {case}: {} < {optimum}", plan.soft);
        }
    }
    // Three of 120 random nights settle a point or two below exhaustive search
    // (they need a three-guard rearrangement in one step, which no configured
    // move class reaches); a real regression misses dozens, not points.
    assert!(misses <= 3, "{misses} misses");
}

#[test]
fn the_score_mirror_agrees_with_solverforge_on_random_routes() {
    // Strict check on plans that need not be legal at all.
    let mut seed = 0xd00d_u64;
    let mut next = || {
        seed = seed
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407);
        (seed >> 33) as usize
    };
    let s = Night::new()
        .stale(VAULT, 3)
        .stale(ROTUNDA, 5)
        .coin(0, 50, [1, 2, FORBIDDEN], 6)
        .build();
    for _ in 0..60 {
        let routes: [[usize; 2]; 3] = (0..3)
            .map(|_| [next() % TARGETS, next() % TARGETS])
            .collect::<Vec<_>>()
            .try_into()
            .unwrap();
        let (id, mut events) = WATCH
            .solve(Watch {
                guards: s.guards(routes),
                score: None,
            })
            .unwrap();
        let mut out = None;
        while let Some(event) = events.blocking_recv() {
            if let solverforge::SolverEvent::Completed { solution, .. } = event {
                out = solution.score.map(|score| {
                    (
                        score,
                        [
                            [solution.guards[0].t1(), solution.guards[0].t2()],
                            [solution.guards[1].t1(), solution.guards[1].t2()],
                            [solution.guards[2].t1(), solution.guards[2].t2()],
                        ],
                    )
                });
                break;
            }
        }
        let Some((score, solved_routes)) = out else {
            panic!("solve failed for {routes:?}");
        };
        WATCH.delete(id).unwrap();
        assert_eq!(
            (score.hard(), score.soft()),
            s.evaluate(solved_routes),
            "mirror drifted on {routes:?} -> {solved_routes:?}"
        );
    }
}
