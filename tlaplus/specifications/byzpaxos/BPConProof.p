// BPConProof.tla as P: Lamport's Byzantine Paxos consensus. A Leader machine per ballot sends 1a, then 1c messages for
// any values (it may be malicious). A good Acceptor holds maxBal, maxVBal, maxVVal and 2avSent; it tells every
// acceptor its 1b, learns the 1b's sent to it (knowsSent), relays a 1c in a 2av when KnowsSafeAt, and votes 2b on a
// ByzQuorum of 2av's for one value. A FakeAcceptor sends any 1b, 2av or 2b as itself. A Learner counts 2b's per ballot
// and value (TLA's state function chosen).
// P differs: ballots count from 1 (0 is TLA's -1); a 1c carries a ballot below it, KnowsSafeAt's c (0 for its first
// case), as a leader picks any; a 2av carries the quorums that made it safe, which TLA leaves to knowsSent. A good
// acceptor waits on a 1c until it knows enough or drops it, and learns one 1b per acceptor and ballot. What leaders
// and fakes send is a body-less pure per message, so any value; the proofs quantify a ballot as a leader's.

event e1a: (bal: int);
event e1b: (bal: int, mbal: int, mval: int, m2av: map[int, int], acc: machine);
event e1c: (bal: int, val: int, from: int);
event e2av: (bal: int, val: int, acc: machine, from: int, q: set[machine], w: set[machine]);
event e2b: (bal: int, val: int, acc: machine, q: set[machine]);
event eOffer; // a leader's own: another 1c
event eLie;   // a fake acceptor's own: another message
event eLearned: (val: int); // told to specs

pure acceptors(): set[machine]; // the good ones
pure learners(): set[machine];
pure ballot(l: Leader): int;
pure isByzQuorum(q: set[machine]): bool;
pure isWeakQuorum(q: set[machine]): bool;
pure offer(l: Leader, k: int): int; // the value of its k-th 1c: any
pure fromOf(l: Leader, k: int): int; // and the c it names, below its ballot
pure junk(f: FakeAcceptor, k: int, i: int): int; // a fake's i-th int in its k-th message: any
pure offers(): int; // how many 1c's a leader sends, and how many messages a fake sends
init-condition forall (m: machine) :: m in acceptors() == m is Acceptor;
init-condition forall (m: machine) :: m in learners() == m is Learner;
init-condition forall (l: Leader) :: 1 <= ballot(l);
init-condition forall (l: Leader, r: Leader) :: ballot(l) == ballot(r) ==> l == r;
init-condition forall (l: Leader, k: int) :: 0 <= fromOf(l, k) && fromOf(l, k) < ballot(l);
init-condition forall (f: FakeAcceptor, k: int) :: 1 <= junk(f, k, 0); // its messages' ballots are ballots
// BQA: a ByzQuorum is of real or fake acceptors, two share a good one; a WeakQuorum has a good one
init-condition forall (q: set[machine], a: machine) :: isByzQuorum(q) && a in q ==> a is Acceptor || a is FakeAcceptor;
init-condition forall (q: set[machine], r: set[machine]) :: isByzQuorum(q) && isByzQuorum(r) ==>
    exists (a: Acceptor) :: a in q && a in r;
init-condition forall (q: set[machine]) :: isWeakQuorum(q) ==> exists (a: Acceptor) :: a in q;
// BQLA, for progress: the good acceptors are both
init-condition isByzQuorum(acceptors()) && isWeakQuorum(acceptors());
// TLA asks for a quorum among the acceptors known of: here more acceptors than a quorum are one, which keeps BQA
init-condition forall (q: set[machine], r: set[machine]) :: isByzQuorum(q) &&
    (forall (a: machine) :: a in q ==> a in r) &&
    (forall (a: machine) :: a in r ==> a is Acceptor || a is FakeAcceptor) ==> isByzQuorum(r);
init-condition forall (q: set[machine], r: set[machine]) :: isWeakQuorum(q) &&
    (forall (a: machine) :: a in q ==> a in r) &&
    (forall (a: machine) :: a in r ==> a is Acceptor || a is FakeAcceptor) ==> isWeakQuorum(r);

machine Leader {
    var k: int;

    start state Start {
        entry {
            var a: machine;
            foreach (a in acceptors())
                invariant forall new (e: event) :: e is e1a;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in acceptors();
            {
                send a, e1a, (bal = ballot(this),); // Phase1a
            }
            send this, eOffer;
            goto Leading;
        }
    }
    state Leading {
        on eOffer do { // Phase1c: any value, and any c for the acceptors to check
            var a: machine;
            foreach (a in acceptors())
                invariant forall new (e: event) :: e is e1c;
                invariant forall new (e: e1c) :: e.bal == ballot(this) && e.from == fromOf(this, k);
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in acceptors();
            {
                send a, e1c, (bal = ballot(this), val = offer(this, k), from = fromOf(this, k));
            }
            k = k + 1;
            if (k < offers()) {
                send this, eOffer;
            }
        }
    }
}

machine Acceptor {
    var maxBal: int;
    var maxVBal: int;
    var maxVVal: int;
    var av: map[int, int];  // 2avSent: per value, the highest ballot of a 2av for it
    var avTop: int;         // the highest ballot of any 2av sent
    var known: map[int, map[machine, (mbal: int, mval: int, m2av: map[int, int])]]; // knowsSent, per ballot
    var got: map[int, map[int, set[machine]]]; // who sent a 2av, per ballot and value
    var q: set[machine];    // KnowsSafeAt's ByzQuorum and WeakQuorum
    var w: set[machine];

    start state Running {
        on e1a do (m: (bal: int)) {
            var a: machine;
            if (m.bal > maxBal) { // Phase1b
                maxBal = m.bal;
                foreach (a in acceptors())
                    invariant forall new (e: event) :: e is e1b;
                    invariant forall new (e: e1b) :: e.bal == maxBal && e.mbal == maxVBal && e.mval == maxVVal &&
                        e.m2av == av && e.acc == this;
                    invariant forall new (e: event) :: forall (n: machine) :: e targets n ==> n in acceptors();
                {
                    send a, e1b, (bal = maxBal, mbal = maxVBal, mval = maxVVal, m2av = av, acc = this);
                }
            }
        }
        on e1b do (m: (bal: int, mbal: int, mval: int, m2av: map[int, int], acc: machine)) { // LearnsSent
            if (!(m.bal in known)) {
                known[m.bal] = default(map[machine, (mbal: int, mval: int, m2av: map[int, int])]);
            }
            if (!(m.acc in known[m.bal])) {
                known[m.bal][m.acc] = (mbal = m.mbal, mval = m.mval, m2av = m.m2av);
            }
        }
        on e1c do (m: (bal: int, val: int, from: int)) {
            var a: machine;
            if (maxBal <= m.bal && avTop < m.bal) {
                Witness(m.bal, m.val, m.from);
                if (isByzQuorum(q) && (m.from == 0 || isWeakQuorum(w))) { // Phase2av, on KnowsSafeAt
                    maxBal = m.bal;
                    avTop = m.bal;
                    av[m.val] = m.bal;
                    foreach (a in acceptors())
                        invariant forall new (e: event) :: e is e2av;
                        invariant forall new (e: e2av) :: e.bal == m.bal && e.val == m.val && e.acc == this &&
                            e.from == m.from && e.q == q && e.w == w;
                        invariant forall new (e: event) :: forall (n: machine) :: e targets n ==> n in acceptors();
                    {
                        if (a != this) {
                            send a, e2av, (bal = m.bal, val = m.val, acc = this, from = m.from, q = q, w = w);
                        }
                    }
                    send this, e2av, (bal = m.bal, val = m.val, acc = this, from = m.from, q = q, w = w);
                } else if ($) {
                    send this, e1c, m; // once it knows more
                }
            }
        }
        on e2av do (m: (bal: int, val: int, acc: machine, from: int, q: set[machine], w: set[machine])) {
            var l: machine;
            if (!(m.bal in got)) {
                got[m.bal] = default(map[int, set[machine]]);
            }
            if (!(m.val in got[m.bal])) {
                got[m.bal][m.val] = default(set[machine]);
            }
            got[m.bal][m.val] += (m.acc);
            if (isByzQuorum(got[m.bal][m.val]) && maxBal <= m.bal) { // Phase2b
                maxBal = m.bal;
                maxVBal = m.bal;
                maxVVal = m.val;
                foreach (l in learners())
                    invariant forall new (e: event) :: e is e2b;
                    invariant forall new (e: e2b) :: e.bal == maxVBal && e.val == maxVVal && e.acc == this &&
                        e.q == got[maxVBal][maxVVal];
                    invariant forall new (e: event) :: forall (n: machine) :: e targets n ==> n in learners();
                {
                    send l, e2b, (bal = maxVBal, val = maxVVal, acc = this, q = got[maxVBal][maxVVal]);
                }
            }
        }
    }

    // KnowsSafeAt(self, b, v)'s witnesses, for the c the 1c names: q, the known 1b's that voted for nothing (c = 0),
    // or for nothing above c and v at c; w, those that reported a 2av for v at c or above
    fun Witness(b: int, v: int, c: int) {
        var a: machine;
        q = default(set[machine]);
        w = default(set[machine]);
        if (!(b in known)) {
            return;
        }
        foreach (a in keys(known[b]))
            invariant forall (x: machine) :: x in q ==> x in known[b] && known[b][x].mbal <= c &&
                (c == 0 ==> known[b][x].mbal == 0) && (c != 0 && known[b][x].mbal == c ==> known[b][x].mval == v);
            invariant forall (x: machine) :: x in w ==> x in known[b] && v in known[b][x].m2av &&
                c <= known[b][x].m2av[v];
        {
            if (known[b][a].mbal <= c && (c != 0 || known[b][a].mbal == 0) &&
                (c == 0 || known[b][a].mbal != c || known[b][a].mval == v)) {
                q += (a);
            }
            if (v in known[b][a].m2av && c <= known[b][a].m2av[v]) {
                w += (a);
            }
        }
    }
}
init-condition forall (a: Acceptor) :: a.maxBal == 0 && a.maxVBal == 0 && a.avTop == 0 &&
    a.av == default(map[int, int]) &&
    a.known == default(map[int, map[machine, (mbal: int, mval: int, m2av: map[int, int])]]) &&
    a.got == default(map[int, map[int, set[machine]]]);

// facceptor: any 1b, 2av or 2b, as itself
machine FakeAcceptor {
    var n: int;

    start state Start {
        entry {
            send this, eLie;
            goto Lying;
        }
    }
    state Lying {
        on eLie do {
            var a: machine;
            var l: machine;
            var m2av: map[int, int];
            if ($) {
                m2av[Any(3)] = Any(4);
                foreach (a in acceptors())
                    invariant forall new (e: event) :: e is e1b;
                    invariant forall new (e: e1b) :: e.acc == this;
                    invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in acceptors();
                {
                    send a, e1b, (bal = Any(0), mbal = Any(1), mval = Any(2), m2av = m2av, acc = this);
                }
            } else if ($) {
                foreach (a in acceptors())
                    invariant forall new (e: event) :: e is e2av;
                    invariant forall new (e: e2av) :: e.acc == this && e.bal == junk(this, n, 0);
                    invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in acceptors();
                {
                    send a, e2av, (bal = Any(0), val = Any(1), acc = this, from = 0, q = default(set[machine]),
                        w = default(set[machine]));
                }
            } else {
                foreach (l in learners())
                    invariant forall new (e: event) :: e is e2b;
                    invariant forall new (e: e2b) :: e.acc == this;
                    invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in learners();
                {
                    send l, e2b, (bal = Any(0), val = Any(1), acc = this, q = default(set[machine]));
                }
            }
            n = n + 1;
            if (n < offers()) {
                send this, eLie;
            }
        }
    }
    fun Any(i: int): int {
        return junk(this, n, i);
    }
}

// chosen: a ByzQuorum sent 2b's for one ballot and value
machine Learner {
    var votes: map[int, map[int, set[machine]]];
    var bal: int; // the ballot it learned from, its value and quorum
    var val: int;
    var quorum: set[machine];

    start state Learning {
        on e2b do (m: (bal: int, val: int, acc: machine, q: set[machine])) {
            if (!(m.bal in votes)) {
                votes[m.bal] = default(map[int, set[machine]]);
            }
            if (!(m.val in votes[m.bal])) {
                votes[m.bal][m.val] = default(set[machine]);
            }
            votes[m.bal][m.val] += (m.acc);
            if (isByzQuorum(votes[m.bal][m.val])) {
                bal = m.bal;
                val = m.val;
                quorum = votes[m.bal][m.val];
                announce eLearned, (val = val,);
                goto Learned;
            }
        }
    }
    state Learned { ignore e2b; }
}
init-condition forall (n: Learner) :: n.votes == default(map[int, map[int, set[machine]]]);

Lemma system {
    invariant all_acceptors: forall (m: machine) :: m in acceptors() == m is Acceptor;
    invariant all_learners: forall (m: machine) :: m in learners() == m is Learner;
    invariant bq_of: forall (q: set[machine], a: machine) :: isByzQuorum(q) && a in q ==>
        a is Acceptor || a is FakeAcceptor;
    invariant bq_meet: forall (q: set[machine], r: set[machine]) :: isByzQuorum(q) && isByzQuorum(r) ==>
        exists (a: Acceptor) :: a in q && a in r;
    invariant wq_good: forall (q: set[machine]) :: isWeakQuorum(q) ==> exists (a: Acceptor) :: a in q;
    invariant ballots: forall (l: Leader, k: int) :: 0 <= fromOf(l, k) && fromOf(l, k) < ballot(l);
    invariant fake_ballots: forall (f: FakeAcceptor, k: int) :: 1 <= junk(f, k, 0);
}
// Who each message goes to; a good acceptor's messages name it
Lemma routing {
    invariant r1a: forall (e: e1a, m: machine) :: sent e && e targets m ==> m is Acceptor;
    invariant r1b: forall (e: e1b, m: machine) :: sent e && e targets m ==> m is Acceptor;
    invariant r1c: forall (e: e1c, m: machine) :: sent e && e targets m ==> m is Acceptor;
    invariant c1c: forall (e: e1c) :: sent e ==> 0 <= e.from && e.from < e.bal;
    invariant led1c: forall (e: e1c) :: sent e ==> exists (r: Leader) :: ballot(r) == e.bal;
    invariant c2av: forall (e: e2av) :: sent e ==> 1 <= e.bal;
    invariant r2av: forall (e: e2av, m: machine) :: sent e && e targets m ==> m is Acceptor;
    invariant r2b: forall (e: e2b, m: machine) :: sent e && e targets m ==> m is Learner;
}
// maxBalInv, 1bInv2, 2avInv1, 2avInv2, accInv (2avSent within maxBal): a good acceptor's 1b, 2av and 2b are at most
// its maxBal; one 1b and one 2av per ballot (all its copies alike); 2avSent holds the highest 2av per value
Lemma acceptance {
    invariant below: forall (a: Acceptor) :: 0 <= a.maxVBal && a.maxVBal <= a.maxBal && a.avTop <= a.maxBal &&
        0 <= a.avTop;
    invariant b1b: forall (e: e1b, a: Acceptor) :: sent e && e.acc == a ==> e.bal <= a.maxBal && e.mbal < e.bal &&
        0 <= e.mbal;
    invariant one_1b: forall (e: e1b, f: e1b) :: sent e && sent f && e.acc is Acceptor && e.acc == f.acc &&
        e.bal == f.bal ==> e.mbal == f.mbal && e.mval == f.mval && e.m2av == f.m2av;
    invariant b2av: forall (e: e2av, a: Acceptor) :: sent e && e.acc == a ==> 0 < e.bal && e.bal <= a.avTop &&
        e.val in a.av && e.bal <= a.av[e.val];
    invariant one_2av: forall (e: e2av, f: e2av) :: sent e && sent f && e.acc is Acceptor && e.acc == f.acc &&
        e.bal == f.bal ==> e.val == f.val;
    invariant av_sent: forall (a: Acceptor, v: int) :: v in a.av ==> a.av[v] <= a.avTop &&
        exists (j: e2av) :: sent j && j.acc == a && j.val == v && j.bal == a.av[v];
    invariant b2b: forall (e: e2b, a: Acceptor) :: sent e && e.acc == a ==> 0 < e.bal && e.bal <= a.maxVBal;
}
// 1bInv1: a good 1b reports 2av's its sender sent, and a vote at most its mbal below its ballot
Lemma promises {
    invariant m2av_sent: forall (f: e1b, v: int) :: sent f && f.acc is Acceptor && v in f.m2av ==>
        f.m2av[v] < f.bal && exists (j: e2av) :: sent j && j.acc == f.acc && j.val == v && j.bal == f.m2av[v];
    invariant promise_highest: forall (f: e1b, x: e2b) :: sent f && sent x && f.acc is Acceptor && x.acc == f.acc &&
        x.bal < f.bal ==> x.bal <= f.mbal;
}
// knowsSentInv: what an acceptor knows of a 1b, that acceptor sent; what it got of a 2av was sent; and a learner's
Lemma knowing {
    invariant known_sent: forall (a: Acceptor, b: int, x: machine) :: b in a.known && x in a.known[b] ==>
        exists (f: e1b) :: sent f && f.acc == x && f.bal == b && f.mbal == a.known[b][x].mbal &&
            f.mval == a.known[b][x].mval && f.m2av == a.known[b][x].m2av;
    invariant got_sent: forall (a: Acceptor, b: int, v: int, x: machine) :: b in a.got && v in a.got[b] &&
        x in a.got[b][v] ==> exists (j: e2av) :: sent j && j.acc == x && j.bal == b && j.val == v;
    invariant counted: forall (n: Learner, b: int, v: int, x: machine) :: b in n.votes && v in n.votes[b] &&
        x in n.votes[b][v] ==> exists (y: e2b) :: sent y && y.acc == x && y.bal == b && y.val == v;
    invariant quorum_voted: forall (n: Learner, x: machine) :: n is Learned && x in n.quorum ==>
        exists (y: e2b) :: sent y && y.acc == x && y.bal == n.bal && y.val == n.val;
    invariant learned_quorum: forall (n: Learner) :: n is Learned ==> isByzQuorum(n.quorum);
}
// 2avInv3 and the 2a's of PCon's refinement: a good 2av's ByzQuorum sent 1b's that show its value safe, its
// WeakQuorum 1b's reporting a 2av for it at its c or above; a good 2b had a ByzQuorum of 2av's
Lemma witnessed {
    invariant av_q: forall (e: e2av, x: Acceptor) :: sent e && e.acc is Acceptor && x in e.q ==>
        exists (f: e1b) :: sent f && f.acc == x && f.bal == e.bal && f.mbal <= e.from &&
            (e.from == 0 ==> f.mbal == 0) && (e.from != 0 && f.mbal == e.from ==> f.mval == e.val);
    invariant av_bq: forall (e: e2av) :: sent e && e.acc is Acceptor ==> isByzQuorum(e.q) && 0 <= e.from &&
        e.from < e.bal;
    invariant av_w: forall (e: e2av, x: Acceptor) :: sent e && e.acc is Acceptor && e.from != 0 && x in e.w ==>
        exists (f: e1b) :: sent f && f.acc == x && f.bal == e.bal && e.val in f.m2av && e.from <= f.m2av[e.val];
    invariant av_wq: forall (e: e2av) :: sent e && e.acc is Acceptor && e.from != 0 ==> isWeakQuorum(e.w);
    invariant av_led: forall (e: e2av) :: sent e && e.acc is Acceptor ==> exists (r: Leader) :: ballot(r) == e.bal;
    invariant b2b_q: forall (x: e2b, y: Acceptor) :: sent x && x.acc is Acceptor && y in x.q ==>
        exists (j: e2av) :: sent j && j.acc == y && j.bal == x.bal && j.val == x.val;
    invariant b2b_bq: forall (x: e2b) :: sent x && x.acc is Acceptor ==> isByzQuorum(x.q);
}
// A good 2av's c is the ballot of a good 2av for its value at c or above (from its WeakQuorum's good one); good 2b's
// of a ballot agree (their ByzQuorums of 2av's share a good acceptor)
Lemma relays {
    invariant from_2av: forall (e: e2av) :: sent e && e.acc is Acceptor && e.from != 0 ==>
        exists (j: e2av) :: sent j && j.acc is Acceptor && j.val == e.val && e.from <= j.bal && j.bal < e.bal;
    invariant one_2b: forall (x: e2b, y: e2b) :: sent x && sent y && x.acc is Acceptor && y.acc is Acceptor &&
        x.bal == y.bal ==> x.val == y.val;
    invariant vote_2av: forall (x: e2b) :: sent x && x.acc is Acceptor ==>
        exists (j: e2av) :: sent j && j.acc is Acceptor && j.bal == x.bal && j.val == x.val;
}
// 1bInv2's vote: a good acceptor's last vote is maxVBal, maxVVal, and its 1b reports that
Lemma votes {
    invariant vote_last: forall (x: e2b, a: Acceptor) :: sent x && x.acc == a && x.bal == a.maxVBal ==>
        x.val == a.maxVVal;
    invariant promise_vote: forall (f: e1b, x: e2b) :: sent f && sent x && f.acc is Acceptor && x.acc == f.acc &&
        x.bal == f.mbal ==> x.val == f.mval;
}
// A good vote by a member of a good 2av's ByzQuorum below it is at most its c, and at c is for its value
Lemma voted {
    invariant at_from: forall (e: e2av, x: e2b) :: sent e && sent x && e.acc is Acceptor && x.acc is Acceptor &&
        x.acc in e.q && x.bal < e.bal ==> x.bal <= e.from && (x.bal == e.from ==> x.val == e.val);
}
// PCon's P1cInv under the refinement, SafeAt unrolled: between a good 2av and any lower ballot lies a good 2av of
// the same value whose ByzQuorum voted for nothing from its c to its own ballot, and the ballot is in between
Lemma safe_at {
    invariant chain: forall (e: e2av, r: Leader) :: sent e && e.acc is Acceptor && ballot(r) < e.bal ==>
        exists (j: e2av) :: sent j && j.acc is Acceptor && j.val == e.val && j.from <= ballot(r) && ballot(r) < j.bal;
}
// A ballot learned below a good 2av is at most its c: their ByzQuorums share a good acceptor
Lemma seen {
    invariant learned_seen: forall (e: e2av, n: Learner) :: sent e && e.acc is Acceptor && n is Learned &&
        n.bal < e.bal ==> n.bal <= e.from && (n.bal == e.from ==> n.val == e.val);
    invariant learned_good: forall (n: Learner) :: n is Learned ==> 0 < n.bal &&
        exists (y: e2b) :: sent y && y.acc is Acceptor && y.bal == n.bal && y.val == n.val;
    invariant learned_led: forall (n: Learner) :: n is Learned ==> exists (r: Leader) :: ballot(r) == n.bal;
}
// The chain from a good 2av down to a learned ballot (a leader's)
Lemma reach {
    invariant chain_learned: forall (e: e2av, n: Learner) :: sent e && e.acc is Acceptor && n is Learned &&
        n.bal < e.bal ==> exists (j: e2av) :: sent j && j.acc is Acceptor && j.val == e.val && j.from <= n.bal &&
            n.bal < j.bal;
}
Lemma later {
    invariant later_2av: forall (e: e2av, n: Learner) :: sent e && e.acc is Acceptor && n is Learned &&
        n.bal < e.bal ==> e.val == n.val;
}
// chosen \subseteq P!chosen and P's Agreement: every value learned is the same, and every good vote from then on
Theorem Agreement {
    invariant one_value: forall (n: Learner, o: Learner) :: n is Learned && o is Learned && n.bal <= o.bal ==>
        n.val == o.val;
    invariant chosen_later: forall (n: Learner, x: e2b) :: n is Learned && sent x && x.acc is Acceptor &&
        n.bal <= x.bal ==> x.val == n.val;
}

// BPConProof.cfg: INVARIANT Inv (TypeOK, P's typing, bmsgsFinite, 1bInv1, 1bInv2, maxBalInv, 2avInv1-3, accInv,
// knowsSentInv), for 3 good acceptors, 1 fake, 2 values and 3 ballots, which TLC left unfinished; here any. Its
// Spec => P!Spec is PConProof's invariants of the 2av's that stand for 1c and 2a messages, and chosen \subseteq
// P!chosen is Agreement
Proof BPConProof_cfg {
    prove system;
    prove routing using system;
    prove acceptance using system, routing;
    prove promises using system, routing, acceptance;
    prove knowing using system, routing;
    prove witnessed using system, routing, acceptance, knowing;
    prove relays using system, routing, acceptance, promises, knowing, witnessed;
    prove votes using system, routing, acceptance, knowing, witnessed, relays;
    prove voted using system, acceptance, promises, witnessed, votes;
    prove safe_at using system, witnessed, relays;
    prove seen using system, acceptance, knowing, witnessed, relays, voted;
    prove reach using system, safe_at, seen;
    prove later using system, acceptance, knowing, witnessed, relays, voted, seen, reach;
    prove Agreement using system, knowing, relays, later, seen;
}
// BPConProof.tla: Invariance (Inv) and Spec => P!Spec as above
Proof BPConProof_proof {
    prove system;
    prove routing using system;
    prove acceptance using system, routing;
    prove promises using system, routing, acceptance;
    prove knowing using system, routing;
    prove witnessed using system, routing, acceptance, knowing;
    prove relays using system, routing, acceptance, promises, knowing, witnessed;
    prove votes using system, routing, acceptance, knowing, witnessed, relays;
    prove voted using system, acceptance, promises, witnessed, votes;
    prove safe_at using system, witnessed, relays;
    prove seen using system, acceptance, knowing, witnessed, relays, voted;
    prove reach using system, safe_at, seen;
    prove later using system, acceptance, knowing, witnessed, relays, voted, seen, reach;
    prove Agreement using system, knowing, relays, later, seen;
}
