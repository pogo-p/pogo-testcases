// LockHS.tla as P: the abstract lock of Lock.tla with two auxiliary variables, so that its steps map onto Peterson's.
// Not a distributed program but a proof technique on behaviours, so one machine, LockHS, holds the spec's variables in
// st and takes its steps itself: each eStep picks a process (TLA's \E self) and runs the one action of procHS it
// enables, or stutters. s, the stuttering variable (Stuttering.tla's PostStutter), is top or a record with id "l1" (its
// only id), ctxt the process and val; here val is 0 for top, ctxt 0 with it. l1(self) starts the stutter at val 2,
// two stuttering steps of self's take it to 1, setting the history variable h_turn to Other(self) (Peterson's a2),
// then to top (a3). Every other action needs s = top. After each step the machine announces st to two specs: LockSpec
// (PROPERTY Spec, Lock's) and PetersonSpec (PROPERTY PSpec, Peterson's under pc_translation, c_translation and
// turn <- h_turn), which hold the refined spec's variables and assert each step is one of its actions or a stutter.

enum tPc { L0, L1, CS, L2 }
enum tLabel { A0, A1, A2, A3, PCS, A4 } // Peterson's pc; PCS is its cs

type tSt = (pc: map[int, tPc], lock: int, hturn: int, ctxt: int, val: int);

event eStep;
event eState: tSt; // the state after a step, for specs

pure proc(i: int): bool = i == 1 || i == 2; // ProcSet
pure other(p: int): int = 3 - p;
pure lockcs(s: tSt, i: int): bool = s.pc[i] == CS || s.pc[i] == L2;
pure stutters(s: tSt, p: int): bool = s.val != 0 && s.ctxt == p;

machine LockHS {
    var st: tSt;

    start state Start { // InitHS
        entry {
            st.pc[1] = L0;
            st.pc[2] = L0;
            st.lock = 1;
            st.hturn = 1;
            announce eState, st;
            send this, eStep;
            goto Run;
        }
    }
    state Run {
        on eStep do {
            var self: int;
            self = choose(2) + 1;
            if (st.val == 0) {
                if (st.pc[self] == L0) { // l0
                    st.pc[self] = L1;
                } else if (st.pc[self] == L1) { // l1HS: l1, starting the stutter
                    if (st.lock == 1) {
                        st.lock = 0;
                        st.pc[self] = CS;
                        st.ctxt = self;
                        st.val = 2;
                    }
                } else if (st.pc[self] == CS) { // cs
                    st.pc[self] = L2;
                } else { // l2
                    st.lock = 1;
                    st.pc[self] = L0;
                }
            } else if (st.ctxt == self) { // l1HS's stuttering steps
                if (st.val == 2) {
                    st.val = 1;
                    st.hturn = other(self);
                } else {
                    st.val = 0;
                    st.ctxt = 0;
                }
            }
            announce eState, st;
            send this, eStep;
        }
    }
}
init-condition forall (m: LockHS, n: LockHS) :: m == n;
init-condition forall (m: LockHS) :: m.st == default(tSt);

// Lock's Next for process i, from (pc, lock) to (q, l)
pure lockStep(pc: map[int, tPc], lock: int, q: map[int, tPc], l: int, i: int): bool =
    q[other(i)] == pc[other(i)] && (
    (pc[i] == L0 && q[i] == L1 && l == lock) ||
    (pc[i] == L1 && lock == 1 && q[i] == CS && l == 0) ||
    (pc[i] == CS && q[i] == L2 && l == lock) ||
    (pc[i] == L2 && q[i] == L0 && l == 1));

// Spec, Lock's: Init, then [Next]_vars
spec LockSpec observes eState {
    var started: bool;
    var pc: map[int, tPc];
    var lock: int;
    start state Watching {
        on eState do (s: tSt) {
            if (!started) {
                assert s.pc[1] == L0 && s.pc[2] == L0 && s.lock == 1, "not Lock's Init";
            } else {
                assert (s.pc == pc && s.lock == lock) || lockStep(pc, lock, s.pc, s.lock, 1) ||
                    lockStep(pc, lock, s.pc, s.lock, 2), "not a step of Lock's";
            }
            started = true;
            pc = s.pc;
            lock = s.lock;
        }
    }
}
init-condition !LockSpec.started && LockSpec.pc == default(map[int, tPc]) && LockSpec.lock == 0;

// pc_translation(p, pc[p], s) is l
pure translates(s: tSt, p: int, l: tLabel): bool =
    (s.pc[p] == L0 && l == A0) || (s.pc[p] == L1 && l == A1) || (s.pc[p] == L2 && l == A4) ||
    (s.pc[p] == CS && !stutters(s, p) && l == PCS) ||
    (s.pc[p] == CS && stutters(s, p) && s.val == 2 && l == A2) ||
    (s.pc[p] == CS && stutters(s, p) && s.val == 1 && l == A3);
// c_translation
pure up(l: tLabel): bool = l == A2 || l == A3 || l == PCS || l == A4;

// Peterson's Next for process i, from (pc, c, turn) to (q, d, t)
pure petersonStep(pc: map[int, tLabel], c: map[int, bool], turn: int, q: map[int, tLabel], d: map[int, bool], t: int,
    i: int): bool =
    q[other(i)] == pc[other(i)] && d[other(i)] == c[other(i)] && (
    (pc[i] == A0 && q[i] == A1 && d[i] == c[i] && t == turn) ||
    (pc[i] == A1 && q[i] == A2 && d[i] && t == turn) ||
    (pc[i] == A2 && q[i] == A3 && d[i] == c[i] && t == other(i)) ||
    (pc[i] == A3 && (!c[other(i)] || turn == i) && q[i] == PCS && d[i] == c[i] && t == turn) ||
    (pc[i] == PCS && q[i] == A4 && d[i] == c[i] && t == turn) ||
    (pc[i] == A4 && q[i] == A0 && !d[i] && t == turn));

// PSpec, Peterson's under the refinement mapping: Init, then [Next]_vars
spec PetersonSpec observes eState {
    var started: bool;
    var pc: map[int, tLabel];
    var c: map[int, bool];
    var turn: int;
    start state Watching {
        on eState do (s: tSt) {
            var q: map[int, tLabel];
            var d: map[int, bool];
            q[1] = label(s, 1);
            q[2] = label(s, 2);
            d[1] = up(q[1]);
            d[2] = up(q[2]);
            if (!started) {
                assert q[1] == A0 && q[2] == A0 && !d[1] && !d[2] && s.hturn == 1, "not Peterson's Init";
            } else {
                assert (q == pc && d == c && s.hturn == turn) ||
                    petersonStep(pc, c, turn, q, d, s.hturn, 1) || petersonStep(pc, c, turn, q, d, s.hturn, 2),
                    "not a step of Peterson's";
            }
            started = true;
            pc = q;
            c = d;
            turn = s.hturn;
        }
    }

    fun label(s: tSt, p: int): tLabel {
        if (s.pc[p] == L0) { return A0; }
        if (s.pc[p] == L1) { return A1; }
        if (s.pc[p] == L2) { return A4; }
        if (!stutters(s, p)) { return PCS; }
        if (s.val == 2) { return A2; }
        assert s.val == 1, "pc_translation: error";
        return A3;
    }
}
init-condition !PetersonSpec.started && PetersonSpec.pc == default(map[int, tLabel]) &&
    PetersonSpec.c == default(map[int, bool]) && PetersonSpec.turn == 0;

// One machine, which starts the specs with its entry and then steps
Lemma steps {
    invariant one: forall (m: LockHS, n: LockHS) :: m == n;
    invariant fresh: forall (m: LockHS) :: m is Start ==> m.st == default(tSt);
    invariant steps: forall (e: eStep, m: LockHS) :: inflight e && e targets m ==> m is Run;
    invariant begun: forall (m: LockHS) :: (m is Run) == LockSpec.started && (m is Run) == PetersonSpec.started;
}

// TypeOKHS: Lock's TypeOK, h_turn \in 1..2, s top or [id |-> "l1", ctxt \in 1..2, val \in 1..2]
Theorem TypeOKHS {
    invariant domain: forall (m: LockHS) :: m is Run ==>
        1 in m.st.pc && 2 in m.st.pc && (forall (i: int) :: i in m.st.pc ==> proc(i));
    invariant lock_bit: forall (m: LockHS) :: m is Run ==> m.st.lock == 0 || m.st.lock == 1;
    invariant hturn: forall (m: LockHS) :: m is Run ==> proc(m.st.hturn);
    invariant stutter: forall (m: LockHS) :: m is Run ==>
        (m.st.val == 0 && m.st.ctxt == 0) || (proc(m.st.ctxt) && (m.st.val == 1 || m.st.val == 2));
}

// LockInv, Lock's: mutual exclusion, and the lock is taken while a process holds it
Theorem LockInv {
    invariant mutex: forall (m: LockHS) :: m is Run ==> !(lockcs(m.st, 1) && lockcs(m.st, 2));
    invariant held: forall (m: LockHS, p: int) :: m is Run && proc(p) && lockcs(m.st, p) ==> m.st.lock == 0;
}

// InvHS: the stuttering process is in cs; h_turn is Other(p) once p is past Peterson's a2
Theorem InvHS {
    invariant stutter_cs: forall (m: LockHS, p: int) :: m is Run && proc(p) && stutters(m.st, p) ==> m.st.pc[p] == CS;
    invariant hturn_other: forall (m: LockHS, p: int) :: m is Run && proc(p) && (m.st.pc[p] == L2 ||
        (m.st.pc[p] == CS && m.st.val == 0) || (stutters(m.st, p) && m.st.val == 1)) ==> m.st.hturn == other(p);
}

// LockSpec holds Lock's variables, pc and lock
Theorem Spec {
    invariant tracks: forall (m: LockHS) :: m is Run ==> LockSpec.pc == m.st.pc && LockSpec.lock == m.st.lock;
}

// PetersonSpec holds Peterson's variables under the mapping
Theorem PSpec {
    invariant domain: forall (m: LockHS) :: m is Run ==>
        1 in PetersonSpec.pc && 2 in PetersonSpec.pc && 1 in PetersonSpec.c && 2 in PetersonSpec.c;
    invariant only: forall (m: LockHS, i: int) :: m is Run ==>
        (i in PetersonSpec.pc ==> proc(i)) && (i in PetersonSpec.c ==> proc(i));
    invariant pc: forall (m: LockHS, p: int) :: m is Run && proc(p) ==> translates(m.st, p, PetersonSpec.pc[p]);
    invariant c: forall (m: LockHS, p: int) :: m is Run && proc(p) ==> PetersonSpec.c[p] == up(PetersonSpec.pc[p]);
    invariant turn: forall (m: LockHS) :: m is Run ==> PetersonSpec.turn == m.st.hturn;
}

// LockHS.cfg: INVARIANTS TypeOKHS InvHS LockInv, PROPERTIES Spec PSpec. Spec and PSpec are the specs' asserts.
Proof LockHS_cfg {
    // one command: the specs' asserts are checked in each, and hold only with all of these
    prove steps, TypeOKHS, LockInv, InvHS, Spec, PSpec;
}

// LockHS.tla's TLAPS: TypingHS, AddingVariables (SpecHS => Spec), MutualExclusionHS, IndInvHS and SpecHS => P!Spec.
// StutterConstantCondition(1..2, 1, LAMBDA j : j-1) is about constants: from 2 or 1, decrementing reaches 1, as
// l1HS's stuttering steps do here.
Proof LockHS_proof {
    prove steps, TypeOKHS, LockInv, InvHS, Spec, PSpec;
}
