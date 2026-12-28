// CRDT.tla (a grow-only counter) as P: a Node machine per node, its counter its view of every node's count (a node
// it hasn't heard of counts 0). Increment adds one to its own count; Gossip(n, o) is n sending o its view, which o
// merges by the maximum. P differs: o merges the view n had when it sent it, which n's own has only grown past since;
// a node gossips to all the others when its view grows, and increments limit() times, FairSpec's "from some point
// only Gossip". MCCRDT.cfg's Reduction shifts all counts down to keep TLC's space finite: a check needs no such thing.

event eGossip: (view: map[machine, int]);
event eStep;
event eCount: (n: machine, view: map[machine, int]); // a node's view after each step, told to specs

pure nodes(): set[machine];
pure limit(): int;
init-condition forall (m: machine) :: m in nodes() == m is Node;

machine Node {
    var counter: map[machine, int];
    var incs: int;

    start state Start {
        entry {
            counter = default(map[machine, int]);
            counter[this] = 0;
            incs = 0;
            announce eCount, (n = this, view = counter);
            send this, eStep;
            goto Counting;
        }
    }
    state Counting {
        on eStep do { // Increment
            if (incs < limit()) {
                counter[this] = counter[this] + 1;
                incs = incs + 1;
                announce eCount, (n = this, view = counter);
                Tell();
                send this, eStep;
            }
        }
        on eGossip do (m: (view: map[machine, int])) { // Gossip
            var k: machine;
            var grew: bool;
            var before: map[machine, int];
            before = counter;
            foreach (k in keys(m.view))
                invariant forall (j: machine) :: j in counter ==> j is Node;
                invariant this in counter && counter[this] == before[this] && (!grew ==> counter == before);
                invariant forall (j: Node) :: j != this && j in counter ==> !(j is Start) && 0 <= counter[j] &&
                    counter[j] <= j.counter[j];
                invariant forall (j: machine) :: j in before ==> j in counter && before[j] <= counter[j];
            {
                if (k != this && (!(k in counter) || m.view[k] > counter[k])) {
                    counter[k] = m.view[k];
                    grew = true;
                }
            }
            if (grew) {
                announce eCount, (n = this, view = counter);
                Tell();
            }
        }
    }
    fun Tell() {
        var o: machine;
        foreach (o in nodes())
            invariant forall new (e: event) :: e is eGossip;
            invariant forall new (e: eGossip) :: e.view == counter;
            invariant forall new (e: eGossip) :: forall (t: machine) :: e targets t ==> t is Node;
        {
            if (o != this) {
                send o, eGossip, (view = counter);
            }
        }
    }
}

Lemma setup {
    invariant nodes: forall (m: machine) :: m in nodes() == m is Node;
}
Lemma routing {
    invariant step_to: forall (e: eStep, m: machine) :: sent e && e targets m ==> m is Node;
    invariant gossip_to: forall (e: eGossip, m: machine) :: sent e && e targets m ==> m is Node;
    invariant step_counting: forall (e: eStep, n: Node) :: inflight e && e targets n ==> n is Counting;
}
// A view in flight is one its sender had: no count in it is above its node's own
Lemma views {
    invariant own: forall (n: Node) :: !(n is Start) ==> n in n.counter && 0 <= n.counter[n];
    invariant kinds: forall (n: Node, m: machine) :: !(n is Start) && m in n.counter ==> m is Node;
    invariant told: forall (e: eGossip, m: machine) :: inflight e && m in e.view ==> m is Node;
    invariant told_below: forall (e: eGossip, m: Node) :: inflight e && m in e.view ==> 0 <= e.view[m] &&
        !(m is Start) && e.view[m] <= m.counter[m];
}
// Safety: no node's view of a count is above its own; TypeOK: counts are naturals
Theorem Safe {
    invariant safety: forall (n: Node, o: Node) :: !(o is Start) && n in o.counter ==> !(n is Start) &&
        0 <= o.counter[n] && o.counter[n] <= n.counter[n];
}

// Monotonicity: a node's view only grows
spec Monotone observes eCount {
    var last: map[machine, map[machine, int]];
    start state Watching {
        on eCount do (m: (n: machine, view: map[machine, int])) {
            var k: machine;
            if (m.n in last) {
                foreach (k in keys(last[m.n])) {
                    assert k in m.view && m.view[k] >= last[m.n][k], "a count went down";
                }
            }
            last[m.n] = m.view;
        }
    }
}
init-condition Monotone.last == default(map[machine, map[machine, int]]);
Lemma seen {
    invariant last: forall (n: Node) :: !(n is Start) ==> n in Monotone.last && Monotone.last[n] == n.counter;
    invariant fresh: forall (n: Node) :: n is Start ==> !(n in Monotone.last);
}

// MCCRDT.cfg, APCRDT.cfg: INVARIANTS TypeOK and Safety, three nodes; the proof is for any number. MCCRDT's
// PROPERTY Convergence is PTst's, as the proof's own liveness is below.
Proof MCCRDT_cfg {
    prove setup, routing, views, seen, Safe;
}
Proof APCRDT_cfg {
    prove setup, routing, views, seen, Safe;
}
// CRDT_proof.tla: THEOREMS TypeCorrect, Safe and Spec => Monotonicity (the spec Monotone); FairSpec => Convergence
// is liveness under FairSpec's fairness, which PTst checks
Proof CRDT_proof {
    prove setup, routing, views, seen, Safe;
}
