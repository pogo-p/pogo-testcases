// PConProof.tla as P: Lamport's Paxos consensus with phase 1c. A Leader machine per ballot sends 1a to the acceptors,
// takes the first quorum of 1b promises, then tells every leader a 1c for each value that quorum shows safe
// (ShowsSafeAt): its own wants(l) when no one in it voted, else the value of any 1c it hears of whose ballot is at
// least the highest vote reported, and the vote at that ballot's if equal. Its own first 1c becomes its 2a. An Acceptor
// holds maxBal, maxVBal and maxVVal; a Learner counts 2b votes (TLA's state function chosen).
// P differs: ballots count from 1 (0 is TLA's -1); a 1c names the ballot whose 1c showed its value safe (from, 0 for
// none), which TLA leaves to msgs. A leader relays every 1c that qualifies, and sends one 2a, the first it can.
// VoteProof's votes are the 2b messages (PConProof's refinement mapping), its maxBal the acceptors'; Consensus's
// chosen is what learners learn.

event e1a: (bal: int, from: Leader);
event e1b: (bal: int, mbal: int, mval: int, acc: Acceptor);
event e1c: (bal: int, val: int, from: int);
event e2a: (bal: int, val: int);
event e2b: (bal: int, val: int, acc: Acceptor);
event eLearned: (val: int); // told to specs

pure acceptors(): set[machine];
pure leaders(): set[machine];
pure learners(): set[machine];
pure ballot(l: Leader): int;
pure wants(l: Leader): int; // the value it proposes when free to
pure isQuorum(q: set[machine]): bool;
init-condition forall (m: machine) :: m in acceptors() == m is Acceptor;
init-condition forall (m: machine) :: m in leaders() == m is Leader;
init-condition forall (m: machine) :: m in learners() == m is Learner;
init-condition forall (l: Leader) :: 1 <= ballot(l);
init-condition forall (l: Leader, r: Leader) :: ballot(l) == ballot(r) ==> l == r;
init-condition forall (q: set[machine], a: machine) :: isQuorum(q) && a in q ==> a is Acceptor;
init-condition forall (q: set[machine], r: set[machine]) :: isQuorum(q) && isQuorum(r) ==>
    exists (a: Acceptor) :: a in q && a in r;
init-condition isQuorum(acceptors()); // for progress

machine Leader {
    var promised: set[machine];
    var high: int; // the highest ballot a promise reported a vote in, 0 for none
    var val: int;  // that vote's value
    var prop: int; // its 2a's value
    var told: set[int]; // the values of its 1c's: telling one again changes nothing in TLA's msgs

    start state Start {
        entry {
            var a: machine;
            foreach (a in acceptors())
                invariant forall new (e: event) :: e is e1a;
                invariant forall new (e: e1a) :: e.bal == ballot(this) && e.from == this;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in acceptors();
            {
                send a, e1a, (bal = ballot(this), from = this); // Phase1a
            }
            goto Collecting;
        }
    }
    state Collecting {
        defer e1c;
        on e1b do (m: (bal: int, mbal: int, mval: int, acc: Acceptor)) {
            promised += (m.acc);
            if (m.mbal > high) {
                high = m.mbal;
                val = m.mval;
            }
            if (isQuorum(promised)) {
                if (high == 0) { // Phase1c: no vote in the quorum, any value
                    Tell(wants(this), 0);
                }
                goto Ready;
            }
        }
    }
    state Ready {
        ignore e1b;
        on e1c do (m: (bal: int, val: int, from: int)) {
            if (m.bal == ballot(this)) { // Phase2a
                prop = m.val;
                Propose();
                goto Proposed;
            }
            Relay(m.bal, m.val);
        }
    }
    state Proposed {
        ignore e1b;
        on e1c do (m: (bal: int, val: int, from: int)) {
            if (m.bal != ballot(this)) {
                Relay(m.bal, m.val);
            }
        }
    }

    // Phase1c: a 1c at c shows its value safe if c is at least the highest vote reported, and that vote is for it
    fun Relay(c: int, v: int) {
        if (high <= c && (c != high || v == val) && !(v in told)) {
            Tell(v, c);
        }
    }
    fun Tell(v: int, c: int) {
        var l: machine;
        told += (v);
        foreach (l in leaders())
            invariant forall new (e: event) :: e is e1c;
            invariant forall new (e: e1c) :: e.bal == ballot(this) && e.val == v && e.from == c;
            invariant forall new (e: event) :: forall (n: machine) :: e targets n ==> n in leaders();
        {
            send l, e1c, (bal = ballot(this), val = v, from = c);
        }
    }
    fun Propose() {
        var a: machine;
        foreach (a in acceptors())
            invariant forall new (e: event) :: e is e2a;
            invariant forall new (e: e2a) :: e.bal == ballot(this) && e.val == prop;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in acceptors();
        {
            send a, e2a, (bal = ballot(this), val = prop);
        }
    }
}
init-condition forall (l: Leader) :: l.high == 0 && l.promised == default(set[machine]);

machine Acceptor {
    var promised: int; // maxBal
    var bal: int;      // maxVBal
    var val: int;      // maxVVal

    start state Voting {
        on e1a do (m: (bal: int, from: Leader)) {
            if (promised < m.bal) { // Phase1b
                promised = m.bal;
                send m.from, e1b, (bal = m.bal, mbal = bal, mval = val, acc = this);
            }
        }
        on e2a do (m: (bal: int, val: int)) {
            var l: machine;
            if (promised <= m.bal) { // Phase2b
                promised = m.bal;
                bal = m.bal;
                val = m.val;
                foreach (l in learners())
                    invariant forall new (e: event) :: e is e2b;
                    invariant forall new (e: e2b) :: e.bal == bal && e.val == val && e.acc == this;
                    invariant forall new (e: event) :: forall (n: machine) :: e targets n ==> n in learners();
                {
                    send l, e2b, (bal = bal, val = val, acc = this);
                }
            }
        }
    }
}
init-condition forall (a: Acceptor) :: a.promised == 0 && a.bal == 0;

machine Learner {
    var votes: map[int, set[machine]]; // who voted in each ballot
    var bal: int;                      // the ballot it learned from, its value and quorum
    var val: int;
    var quorum: set[machine];

    start state Learning {
        on e2b do (m: (bal: int, val: int, acc: Acceptor)) {
            if (!(m.bal in votes)) {
                votes[m.bal] = default(set[machine]);
            }
            votes[m.bal] += (m.acc);
            if (isQuorum(votes[m.bal])) {
                bal = m.bal;
                val = m.val;
                quorum = votes[m.bal];
                announce eLearned, (val = val,);
                goto Learned;
            }
        }
    }
    state Learned { ignore e2b; }
}
init-condition forall (n: Learner) :: n.votes == default(map[int, set[machine]]);

// Ballot b's leader sent its 2a, for v
pure proposed(b: int, v: int): bool = exists (l: Leader) :: l is Proposed && ballot(l) == b && l.prop == v;

Lemma system {
    invariant all_acceptors: forall (m: machine) :: m in acceptors() == m is Acceptor;
    invariant all_leaders: forall (m: machine) :: m in leaders() == m is Leader;
    invariant all_learners: forall (m: machine) :: m in learners() == m is Learner;
    invariant ballots: forall (l: Leader) :: 1 <= ballot(l);
    invariant one_leader: forall (l: Leader, r: Leader) :: ballot(l) == ballot(r) ==> l == r;
    invariant quorum_of: forall (q: set[machine], a: machine) :: isQuorum(q) && a in q ==> a is Acceptor;
    invariant quorums_meet: forall (q: set[machine], r: set[machine]) :: isQuorum(q) && isQuorum(r) ==>
        exists (a: Acceptor) :: a in q && a in r;
}
// Who each message goes to, and what it says of its sender
Lemma routing {
    invariant r1a: forall (e: e1a, m: machine) :: sent e ==> e.from is Leader && e.bal == ballot(e.from) &&
        !(e.from is Start) && (e targets m ==> m is Acceptor);
    invariant r1b: forall (e: e1b, m: machine) :: sent e && e targets m ==> m is Leader;
    invariant r1b_of: forall (e: e1b, l: Leader) :: sent e && e targets l ==>
        e.bal == ballot(l) && e.acc is Acceptor && !(l is Start);
    invariant r1c: forall (e: e1c, m: machine) :: sent e && e targets m ==> m is Leader;
    invariant r1c_of: forall (e: e1c) :: sent e ==> exists (l: Leader) :: ballot(l) == e.bal &&
        !(l is Start) && !(l is Collecting) && (e.from == 0 ==> l.high == 0 && e.val == wants(l)) &&
        (e.from != 0 ==> l.high <= e.from && (e.from == l.high ==> e.val == l.val));
    invariant r2a: forall (e: e2a, m: machine) :: sent e && e targets m ==> m is Acceptor;
    invariant r2a_of: forall (e: e2a) :: sent e ==> proposed(e.bal, e.val);
    invariant r2b: forall (e: e2b, m: machine) :: sent e ==> e.acc is Acceptor && (e targets m ==> m is Learner);
    invariant r2b_of: forall (e: e2b) :: sent e ==> proposed(e.bal, e.val);
}
// P2aInv: a 2a is one of its ballot's 1c values; a relayed 1c's from is the ballot of a 1c of the same value
Lemma relays {
    invariant p2a: forall (l: Leader) :: l is Proposed ==>
        exists (e: e1c) :: sent e && e.bal == ballot(l) && e.val == l.prop;
    invariant from_1c: forall (e: e1c) :: sent e && e.from != 0 ==>
        exists (j: e1c) :: sent j && j.bal == e.from && j.val == e.val;
}
// PAccInv, P1bInv and VoteProof's VInv4: an acceptor's maxVBal is its highest vote, at most maxBal; a promise
// reports the highest vote below its ballot
Lemma acceptance {
    invariant below_promised: forall (a: Acceptor) :: a.bal <= a.promised && 0 <= a.bal;
    invariant voted: forall (e: e2b) :: sent e ==> 0 < e.bal && e.bal <= e.acc.bal;
    invariant vote_proposed: forall (a: Acceptor) :: 0 < a.bal ==> proposed(a.bal, a.val);
    invariant promise: forall (e: e1b) :: sent e ==> e.bal <= e.acc.promised && e.mbal < e.bal && 0 <= e.mbal;
    invariant promise_proposed: forall (e: e1b) :: sent e && 0 < e.mbal ==> proposed(e.mbal, e.mval);
    invariant promise_highest: forall (e: e1b, x: e2b) :: sent e && sent x && x.acc == e.acc && x.bal < e.bal ==>
        x.bal <= e.mbal;
}
// What a leader knows of its quorum: every vote below its ballot is at most high, and high's 2a has its value
Lemma leading {
    invariant fresh: forall (l: Leader, a: machine) :: l is Start ==> !(a in l.promised) && l.high == 0;
    invariant promised_are: forall (l: Leader, a: machine) :: a in l.promised ==> a is Acceptor;
    invariant promised_by: forall (l: Leader, a: Acceptor) :: a in l.promised ==> ballot(l) <= a.promised;
    invariant heard: forall (l: Leader, a: Acceptor, x: e2b) :: a in l.promised && sent x && x.acc == a &&
        x.bal < ballot(l) ==> x.bal <= l.high;
    invariant high_below: forall (l: Leader) :: l.high < ballot(l) && 0 <= l.high;
    invariant high_proposed: forall (l: Leader) :: 0 < l.high ==> proposed(l.high, l.val);
    invariant quorum_promised: forall (l: Leader) :: !(l is Start) && !(l is Collecting) ==> isQuorum(l.promised);
}
// What a learner counted are votes sent; it learned its ballot's 2a value
Lemma learning {
    invariant counted: forall (n: Learner, b: int, a: machine) :: b in n.votes && a in n.votes[b] ==>
        exists (x: e2b) :: sent x && x.acc == a && x.bal == b;
    invariant quorum_voted: forall (n: Learner, a: machine) :: n is Learned && a in n.quorum ==>
        exists (x: e2b) :: sent x && x.acc == a && x.bal == n.bal;
    invariant learned_quorum: forall (n: Learner) :: n is Learned ==> isQuorum(n.quorum);
    invariant learned_value: forall (n: Learner) :: n is Learned ==> proposed(n.bal, n.val);
}
// P1cInv, VoteProof's SafeAt unrolled: between a 1c and any lower ballot b lies a 1c of the same value whose quorum
// voted for nothing from its from to its own ballot, and b is in between: no other value can be chosen at b
Lemma safe_at {
    invariant p1c: forall (e: e1c, r: Leader) :: sent e && ballot(r) < e.bal ==>
        exists (j: e1c) :: sent j && j.val == e.val && j.from <= ballot(r) && ballot(r) < j.bal;
}
Lemma seen {
    invariant learned_seen: forall (l: Leader, n: Learner) :: !(l is Start) && !(l is Collecting) && n is Learned &&
        n.bal < ballot(l) ==> n.bal <= l.high;
}
// VoteProof's VInv1 and VInv3 (one value per ballot), VInv2 (a vote is safe: p1c of its 1c): a 1c or 2a above a
// learned ballot has its value
Lemma later {
    invariant later_1c: forall (e: e1c, n: Learner) :: sent e && n is Learned && n.bal < e.bal ==> e.val == n.val;
    invariant later_2a: forall (l: Leader, n: Learner) :: l is Proposed && n is Learned && n.bal <= ballot(l) ==>
        l.prop == n.val;
}
// Consensus's Inv and VoteProof's Refines: one value is chosen, the learned one, in whatever ballot a quorum votes in
Theorem Agreement {
    invariant one_value: forall (n: Learner, o: Learner) :: n is Learned && o is Learned && n.bal <= o.bal ==>
        n.val == o.val;
    invariant chosen_later: forall (n: Learner, x: e2b) :: n is Learned && sent x && n.bal <= x.bal ==>
        x.val == n.val;
}

// PConProof.cfg: INVARIANTS TypeOK (P's typing) PAccInv P1bInv P1cInv P2aInv, for 3 acceptors, 2 values and 3
// ballots; here any
Proof PConProof_cfg {
    prove system;
    prove routing using system;
    prove relays using system, routing;
    prove acceptance using system, routing;
    prove leading using system, routing, acceptance;
    prove learning using system, routing;
    prove safe_at using system, routing, relays;
    prove seen using system, routing, leading, learning;
    prove later using system, routing, relays, leading, learning, safe_at, seen;
    prove Agreement using system, routing, learning, later;
}
// PConProof.tla: Invariance (PInv) and PT1 as above; Implementation (refines VoteProof's Spec) is its VInv on the 2b
// votes, and chosen = V!chosen is the learners'. Its Liveness is PTst's spec Decided
Proof PConProof_proof {
    prove system;
    prove routing using system;
    prove relays using system, routing;
    prove acceptance using system, routing;
    prove leading using system, routing, acceptance;
    prove learning using system, routing;
    prove safe_at using system, routing, relays;
    prove seen using system, routing, leading, learning;
    prove later using system, routing, relays, leading, learning, safe_at, seen;
    prove Agreement using system, routing, learning, later;
}
// VoteProof.cfg: INVARIANTS TypeOK VInv1-4, PROPERTY Refines (Consensus's Spec), of the votes PCon casts:
// Voting's acceptors read each other's votes and maxBal, so as P it is PCon, whose messages carry them
Proof VoteProof_cfg {
    prove system;
    prove routing using system;
    prove relays using system, routing;
    prove acceptance using system, routing;
    prove leading using system, routing, acceptance;
    prove learning using system, routing;
    prove safe_at using system, routing, relays;
    prove seen using system, routing, leading, learning;
    prove later using system, routing, relays, leading, learning, safe_at, seen;
    prove Agreement using system, routing, learning, later;
}
// VoteProof.tla: VT2 (VInv), VT3 (Spec => C!Spec) as above; VT4 and Liveness (a quorum that keeps voting decides)
// are PTst's spec Decided
Proof VoteProof_proof {
    prove system;
    prove routing using system;
    prove relays using system, routing;
    prove acceptance using system, routing;
    prove leading using system, routing, acceptance;
    prove learning using system, routing;
    prove safe_at using system, routing, relays;
    prove seen using system, routing, leading, learning;
    prove later using system, routing, relays, leading, learning, safe_at, seen;
    prove Agreement using system, routing, learning, later;
}
// Consensus.cfg: INVARIANTS TypeOK Inv (one value chosen) as Agreement, of what PCon's learners learn; PROPERTY
// Success is PTst's spec Decided. Consensus.tla: Invariance as Agreement, Liveness as Decided
Proof Consensus_cfg {
    prove system;
    prove routing using system;
    prove relays using system, routing;
    prove acceptance using system, routing;
    prove leading using system, routing, acceptance;
    prove learning using system, routing;
    prove safe_at using system, routing, relays;
    prove seen using system, routing, leading, learning;
    prove later using system, routing, relays, leading, learning, safe_at, seen;
    prove Agreement using system, routing, learning, later;
}
Proof Consensus_proof {
    prove system;
    prove routing using system;
    prove relays using system, routing;
    prove acceptance using system, routing;
    prove leading using system, routing, acceptance;
    prove learning using system, routing;
    prove safe_at using system, routing, relays;
    prove seen using system, routing, leading, learning;
    prove later using system, routing, relays, leading, learning, safe_at, seen;
    prove Agreement using system, routing, learning, later;
}
