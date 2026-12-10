use super::*;

const VAULT: usize = 0;
const EMERALD: usize = 1;
const BRONZE: usize = 2;
const RN: usize = 3;
const RSE: usize = 5;
const NOISE: i64 = 100;

fn reach() -> [u32; POSTS] {
    let edges = [
        (0, 1),
        (0, 2),
        (3, 4),
        (4, 5),
        (5, 6),
        (6, 7),
        (7, 8),
        (8, 3),
    ];
    let mut reach = [0; POSTS];
    for (p, mask) in reach.iter_mut().enumerate() {
        *mask = 1 << p;
    }
    for (a, b) in edges {
        reach[a] |= 1 << b;
        reach[b] |= 1 << a;
    }
    reach
}

fn situation(noise: &[usize]) -> Situation {
    let mut values = [30, 20, 3, 4, 1, 0, 6, 3, 5];
    for &p in noise {
        values[p] += NOISE;
    }
    Situation {
        starts: [VAULT, EMERALD, RSE],
        reach: reach(),
        values,
    }
}

fn best(s: &Situation) -> ([usize; 3], i64) {
    let mut best = ([0; 3], i64::MIN);
    let mut ties = 0;
    for a in 0..POSTS {
        for b in 0..POSTS {
            for c in 0..POSTS {
                let (hard, soft) = s.evaluate([a, b, c]);
                if hard == 0 && soft > best.1 {
                    best = ([a, b, c], soft);
                    ties = 0;
                } else if hard == 0 && soft == best.1 {
                    ties += 1;
                }
            }
        }
    }
    assert_eq!(ties, 0, "the lesson fixtures need a single best plan");
    best
}

fn solved(noise: &[usize]) -> [usize; 3] {
    let s = situation(noise);
    let plan = plan(s).unwrap();
    let (posts, soft) = best(&s);
    assert_eq!(
        (plan.posts, plan.soft),
        (posts, soft),
        "SolverForge missed the optimum"
    );
    assert_eq!(
        s.evaluate(plan.posts),
        (0, plan.soft),
        "score mirror drifted"
    );
    plan.posts
}

#[test]
fn quiet_watch_holds_both_doors() {
    let posts = solved(&[]);
    assert_eq!(&posts[..2], &[VAULT, EMERALD]);
}

#[test]
fn a_coin_at_the_guarded_door_pins_its_guard() {
    let posts = solved(&[EMERALD]);
    assert_eq!(&posts[..2], &[VAULT, EMERALD]);
}

#[test]
fn a_coin_by_the_vault_hands_the_vault_to_b() {
    let posts = solved(&[BRONZE]);
    assert_eq!(
        &posts[..2],
        &[BRONZE, VAULT],
        "A investigates, B covers the Vault"
    );
}

#[test]
fn pin_and_pull_leaves_the_vault_empty() {
    let posts = solved(&[EMERALD, BRONZE]);
    assert_eq!(&posts[..2], &[BRONZE, EMERALD]);
    assert!(!posts.contains(&VAULT));
}

#[test]
fn a_rotunda_coin_only_moves_the_floor_patrol() {
    let mut s = situation(&[]);
    s.starts[2] = RN;
    s.values[4] += NOISE;
    let plan = plan(s).unwrap();
    assert_eq!(plan.posts, [VAULT, EMERALD, 4]);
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
    for _ in 0..200 {
        let mut s = situation(&[]);
        let mut used = 0u32;
        for g in 0..3 {
            let mut p = next() % POSTS;
            while used & (1 << p) != 0 {
                p = (p + 1) % POSTS;
            }
            used |= 1 << p;
            s.starts[g] = p;
        }
        for v in &mut s.values {
            *v = (next() % 40) as i64 + if next() % 5 == 0 { NOISE } else { 0 };
        }
        let mut optimum = i64::MIN;
        for a in 0..POSTS {
            for b in 0..POSTS {
                for c in 0..POSTS {
                    let (hard, soft) = s.evaluate([a, b, c]);
                    if hard == 0 {
                        optimum = optimum.max(soft);
                    }
                }
            }
        }
        let plan = plan(s).unwrap();
        assert_eq!(s.evaluate(plan.posts), (0, plan.soft));
        assert_eq!(plan.soft, optimum, "{s:?}");
    }
}
