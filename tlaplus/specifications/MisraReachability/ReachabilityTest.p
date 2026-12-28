// ReachabilityTest.tla as P: a test of definitions, not a distributed program. nodes() are the Node machines, which do
// nothing, and Succ[n] is succ(n), any graph. Test, the lemmas Reachable0-3 of ReachabilityProofs, is over paths of
// any length; TLC and check (PTst) evaluate it on small graphs.
// cvc5 finds no path for an exists and does no induction, so machines do: Extend builds a path, and Walk follows one a
// node per event, so that its invariants are the induction. Their variables start as anything the init conditions
// allow, so what holds once they are Done holds for every path, node and set.

machine Node { start state Idle {} }
event eStep;                                                    // Walk's own: take the path's next node

pure nodes(): set[Node];
pure succ(n: Node): set[Node];
init-condition !(default(Node) in nodes()) && forall (n: Node) :: n in nodes();
init-condition forall (n: Node) :: !(default(Node) in succ(n)); // SuccAssump

// IsPathFromTo, ExistsPath and ReachableFrom
pure isPath(p: seq[Node], m: Node, n: Node): bool = sizeof(p) > 0 && p[0] == m && p[sizeof(p) - 1] == n &&
    forall (i: int) :: 0 <= i && i < sizeof(p) - 1 ==> p[i + 1] in succ(p[i]);
pure existsPath(m: Node, n: Node): bool = exists (p: seq[Node]) :: isPath(p, m, n);
pure reachableFrom(s: set[Node], n: Node): bool = exists (m: Node) :: m in s && existsPath(m, n);

// the path <<a>>, and a before any path p from a successor of a to b
machine Extend {
    var a: Node;
    var b: Node;
    var p: seq[Node];
    var one: seq[Node];
    var longer: seq[Node];
    start state Start {
        entry {
            one = default(seq[Node]);
            one += (0, a);
            longer = p;
            longer += (0, a);
            goto Done;
        }
    }
    state Done {}
}
init-condition forall (x: Extend) :: x.a != default(Node) && isPath(x.p, x.p[0], x.b) && x.p[0] in succ(x.a);

// follows any path p to b that starts in s or t, where s's successors are in s or t. q is p from its first node
// outside s, so a path from t; if every node is in s, q stays empty and so b is in s
machine Walk {
    var s: set[Node];
    var t: set[Node];
    var b: Node;
    var p: seq[Node];
    var i: int;
    var q: seq[Node];
    start state Start {
        entry {
            i = 0;
            q = default(seq[Node]);
            if (!(p[0] in s)) {
                q += (0, p[0]);
            }
            send this, eStep;
            goto Walking;
        }
    }
    state Walking {
        on eStep do {
            if (i == sizeof(p) - 1) {
                goto Done;
            }
            i = i + 1;
            if (sizeof(q) > 0 || !(p[i] in s)) {
                q += (sizeof(q), p[i]);
            }
            send this, eStep;
        }
    }
    state Done {}
}
init-condition forall (w: Walk) :: isPath(w.p, w.p[0], w.b) && (w.p[0] in w.s || w.p[0] in w.t);
init-condition forall (w: Walk, k: int) :: 0 <= k && k < sizeof(w.p) ==> w.p[k] is Node; // Seq(Nodes): no null
init-condition forall (w: Walk, j: Node, k: Node) :: j in w.s && k in succ(j) ==> k in w.s || k in w.t;

Lemma extend {
    invariant given: forall (x: Extend) :: x.a != default(Node) && isPath(x.p, x.p[0], x.b) && x.p[0] in succ(x.a);
    invariant edge: forall (x: Extend, k: int) :: 0 <= k && k < sizeof(x.p) - 1 ==> x.p[k + 1] in succ(x.p[k]);
    invariant one: forall (x: Extend) :: x is Done ==> isPath(x.one, x.a, x.a);
    invariant size: forall (x: Extend) :: x is Done ==> sizeof(x.longer) == sizeof(x.p) + 1 && x.longer[0] == x.a;
    invariant shifted: forall (x: Extend, k: int) :: x is Done && 1 <= k && k <= sizeof(x.p) ==>
        x.longer[k] == x.p[k - 1];
    invariant ends: forall (x: Extend) :: x is Done ==> x.longer[sizeof(x.longer) - 1] == x.b;
    invariant edges: forall (x: Extend, k: int) :: x is Done && 0 <= k && k < sizeof(x.longer) - 1 ==>
        x.longer[k + 1] in succ(x.longer[k]);
    invariant longer: forall (x: Extend) :: x is Done ==> isPath(x.longer, x.a, x.b);
}
// what Walk is given, and its one event at a time
Lemma walk {
    invariant steps: forall (e: eStep, m: machine) :: sent e && e targets m ==> m is Walk;
    invariant one_step: forall (e: eStep, f: eStep, w: Walk) :: inflight e && inflight f && e targets w &&
        f targets w ==> e == f && w is Walking;
    invariant ends: forall (w: Walk) :: 0 < sizeof(w.p) && w.p[sizeof(w.p) - 1] == w.b &&
        (w.p[0] in w.s || w.p[0] in w.t);
    invariant real: forall (w: Walk, k: int) :: 0 <= k && k < sizeof(w.p) ==> w.p[k] is Node;
    invariant edge: forall (w: Walk, k: int) :: 0 <= k && k < sizeof(w.p) - 1 ==> w.p[k + 1] in succ(w.p[k]);
    invariant closed: forall (w: Walk, j: Node, k: Node) :: j in w.s && k in succ(j) ==> k in w.s || k in w.t;
}
// p's nodes up to i are in s, or q is a path from t to p[i]
Lemma part {
    invariant at: forall (w: Walk) :: !(w is Start) ==> 0 <= w.i && w.i < sizeof(w.p);
    invariant inside: forall (w: Walk) :: !(w is Start) && sizeof(w.q) == 0 ==> w.p[w.i] in w.s;
    invariant first: forall (w: Walk) :: !(w is Start) && 0 < sizeof(w.q) ==> w.q[0] in w.t && w.q[0] is Node;
    invariant last: forall (w: Walk) :: !(w is Start) && 0 < sizeof(w.q) ==> w.q[sizeof(w.q) - 1] == w.p[w.i];
    invariant edges: forall (w: Walk, k: int) :: !(w is Start) && 0 <= k && k < sizeof(w.q) - 1 ==>
        w.q[k + 1] in succ(w.q[k]);
    invariant done: forall (w: Walk) :: w is Done ==> w.i == sizeof(w.p) - 1;
    invariant to_b: forall (w: Walk) :: w is Done && 0 < sizeof(w.q) ==> w.q[sizeof(w.q) - 1] == w.b;
    invariant path: forall (w: Walk) :: w is Done && 0 < sizeof(w.q) ==> isPath(w.q, w.q[0], w.b);
    invariant over: forall (w: Walk) :: w is Done && sizeof(w.q) == 0 ==> w.b in w.s;
}

// Test: Reachable0-3, of any graph. Reachable1 is S \cup ReachableFrom(T) = ReachableFrom(S \cup T), and Reachable2
// ReachableFrom(S) = ReachableFrom(S \cup Succ[n]) for n in S. reachable1 and 2 prove that the right side is in the
// left; reachable0 and monotone give the other inclusion
Theorem Test {
    invariant reachable0: forall (x: Extend, s: set[Node]) :: x is Done && x.a in s ==> reachableFrom(s, x.a);
    invariant monotone: forall (s: set[Node], u: set[Node], n: Node) :: (forall (k: Node) :: k in s ==> k in u) &&
        reachableFrom(s, n) ==> reachableFrom(u, n);
    invariant reachable1: forall (w: Walk) :: w is Done ==> w.b in w.s || reachableFrom(w.t, w.b);
    invariant reachable2: forall (x: Extend, s: set[Node]) :: x is Done && x.a in s ==> reachableFrom(s, x.b);
    invariant reachable3: forall (n: Node) :: !reachableFrom(default(set[Node]), n);
}

// MCReachabilityTestAllGraphs.cfg: TLC evaluates the ASSUME that Test holds, on every Succ of 3 nodes
Proof MCReachabilityTestAllGraphs_cfg {
    prove extend_given, extend_edge, extend_one;
    prove extend_size, extend_shifted;
    prove extend_ends using extend_given, extend_size, extend_shifted;
    prove extend_edges using extend_given, extend_edge, extend_size, extend_shifted;
    prove extend_longer using extend_size, extend_ends, extend_edges;
    prove walk;
    prove part_at, part_done using walk;
    prove part_inside using walk, part_at;
    prove part_first using walk, part_at, part_inside;
    prove part_last, part_edges using walk, part_at;
    prove part_to_b using walk_ends, part_done, part_last;
    prove part_path using part_to_b, part_edges;
    prove part_over using walk_ends, part_done, part_inside;
    prove Test_reachable0, Test_reachable2 using extend_given, extend_one, extend_longer;
    prove Test_reachable1 using part_first, part_path, part_over;
    prove Test_monotone, Test_reachable3;
}

// MCReachabilityTestRandomGraphs.cfg: Test on 5 random Succs of 4 nodes, by the lemmas proved above
Proof MCReachabilityTestRandomGraphs_cfg {
    prove Test_reachable0, Test_reachable2 using extend_given, extend_one, extend_longer;
    prove Test_reachable1 using part_first, part_path, part_over;
    prove Test_monotone, Test_reachable3;
}
