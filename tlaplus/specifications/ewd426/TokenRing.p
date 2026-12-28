// TokenRing.tla (EWD426) as P: the counters c are shared registers, read by the next node and written by their own,
// in one step, which the algorithm needs (a copy read earlier and acted on later makes a second token). So the
// registers are a Registers machine serving each Node's eMove: a node of the ring keeps asking to move, and the
// registers apply its rule when it is privileged. Node 0 (leader()) sets c[0] to c[N-1] plus 1, mod M, when the
// two are equal (CreateToken); another node copies c of pred(node) when they differ (PassToken). Counters start
// anywhere in 0..M-1. The registers announce every counter, at the start and on change, for PTst.

event eMove: (n: Node);
event eMoved;
event eSet: (n: Node, c: int);

// The ring: rank(n) is TLA's n, leader() is node 0 and pred(n) is rank(n) - 1, or N-1 for node 0; M() is M
pure leader(): Node;
pure pred(n: Node): Node;
pure rank(n: Node): int;
pure M(): int;
pure initial(n: Node): int; // Init: c \in [Node -> 0..M-1]
pure registers(): Registers;
init-condition leader() is Node && rank(leader()) == 0 && M() >= 1 && registers() is Registers;
init-condition forall (n: Node) :: pred(n) is Node && rank(n) >= 0 && 0 <= initial(n) && initial(n) < M();
init-condition forall (n: Node) :: n != leader() ==> rank(pred(n)) == rank(n) - 1;
init-condition forall (n: Node) :: rank(n) <= rank(pred(leader())) && rank(n) <= M(); // N <= M + 1
init-condition forall (n: Node, m: Node) :: rank(n) == rank(m) ==> n == m;

machine Registers {
    var c: map[Node, int];
    start state Start {
        defer eMove;
        entry {
            c = default(map[Node, int]);
            goto Serving;
        }
    }
    state Serving {
        on eMove do (m: (n: Node)) {
            var p: Node;
            p = pred(m.n);
            Load(m.n);
            Load(p);
            if (m.n == leader() && c[m.n] == c[p]) { // CreateToken
                c[m.n] = (c[p] + 1) % M();
                announce eSet, (n = m.n, c = c[m.n]);
            } else if (m.n != leader() && c[m.n] != c[p]) { // PassToken
                c[m.n] = c[p];
                announce eSet, (n = m.n, c = c[m.n]);
            }
            send m.n, eMoved;
        }
    }
    // a register is its initial value until first read
    fun Load(n: Node) {
        if (!(n in c)) {
            c[n] = initial(n);
            announce eSet, (n = n, c = c[n]);
        }
    }
}

machine Node {
    start state Start {
        entry {
            send registers(), eMove, (n = this,);
            goto Moving;
        }
    }
    state Moving {
        on eMoved do {
            send registers(), eMove, (n = this,);
        }
    }
}

Lemma ring {
    invariant leader_node: leader() is Node && M() >= 1 && registers() is Registers;
    invariant preds: forall (n: Node) :: pred(n) is Node && 0 <= initial(n) && initial(n) < M();
}
// TypeOK: every counter is in 0..M-1
Theorem TypeOK {
    invariant counters: forall (r: Registers, n: Node) :: !(r is Start) && n in r.c ==> 0 <= r.c[n] && r.c[n] < M();
    invariant moves: forall (e: eMove, m: machine) :: sent e && e targets m ==> m is Registers && e.n is Node;
}

// TokenRing.cfg: INVARIANT TypeOK, for N = M = 6; here any ring and M. PROPERTY Stab (eventually always one token)
// is PTst's spec.
Proof TokenRing_cfg {
    prove ring, TypeOK;
}
// APTokenRing.cfg: TypeOK, for Apalache
Proof APTokenRing_cfg {
    prove ring, TypeOK;
}
// SimTokenRing.cfg: not translated: runs TLC to stabilization over and over, writing the step counts to a CSV file
// for an R script; it checks TypeOK, as above
