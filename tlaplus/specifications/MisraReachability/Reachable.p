// Reachable.tla as P: not a distributed program, so one Misra machine holds marked and vroot and takes PCal's step a
// itself, an eStep it sends itself, until vroot is empty (pc = "Done": state Done). Nodes are Node machines, which do
// nothing: P's finite sort whose sets a pure function may take. Succ[n] is succ(n), ReachableFrom(S) is rf(S, n) and
// Reachable is rf(rootSet(), n). rf has no body: its init conditions are Reachable0-3, the lemmas ReachableProofs
// takes from ReachabilityProofs (ReachabilityTest.p proves them of paths), with S \cup T a set u holding both.
// P has no set union: S \cup T is cup(S, T), a pure without a body whose init conditions say what it holds. On Done
// the machine announces marked.

event eStep;
event eDone: (marked: set[Node]);

machine Node { start state Idle {} }

pure root(): Node;
pure rootSet(): set[Node];
pure succ(n: Node): set[Node];
pure rf(s: set[Node], n: Node): bool;
pure cup(a: set[Node], b: set[Node]): set[Node];
init-condition forall (a: set[Node], b: set[Node], n: Node) :: n in cup(a, b) == (n in a || n in b);
init-condition forall (a: set[Node], b: set[Node]) :: !(default(Node) in cup(a, b));
// Sets with the same nodes are equal, so ReachableFrom gives them the same answer (TLA's set extensionality)
init-condition forall (a: set[Node], b: set[Node], n: Node) :: (forall (k: Node) :: k in a == k in b) ==>
    rf(a, n) == rf(b, n);
init-condition root() is Node && !(default(Node) in rootSet()) && forall (n: Node) :: n in rootSet() == (n == root());
init-condition forall (n: Node) :: !(default(Node) in succ(n)); // SuccAssump
// Reachable0: S \subseteq ReachableFrom(S)
init-condition forall (s: set[Node], n: Node) :: n in s ==> rf(s, n);
// Reachable1: if Succ[n] \subseteq S \cup T for n in S, then S \cup ReachableFrom(T) = ReachableFrom(S \cup T)
init-condition forall (s: set[Node], t: set[Node], u: set[Node], n: Node) ::
    (forall (k: Node) :: k in u == (k in s || k in t)) &&
    (forall (j: Node, k: Node) :: j in s && k in succ(j) ==> k in s || k in t) ==>
    (n in s || rf(t, n)) == rf(u, n);
// Reachable2: ReachableFrom(S) = ReachableFrom(S \cup Succ[n]) for n in S
init-condition forall (s: set[Node], u: set[Node], n: Node, m: Node) :: n in s &&
    (forall (k: Node) :: k in u == (k in s || k in succ(n))) ==> rf(s, m) == rf(u, m);
// Reachable3: ReachableFrom({}) = {}
init-condition forall (n: Node) :: !rf(default(set[Node]), n);

machine Misra {
    var marked: set[Node];
    var vroot: set[Node];
    start state Start {
        entry {
            marked = default(set[Node]);
            vroot = rootSet();
            send this, eStep;
            goto Running;
        }
    }
    state Running {
        on eStep do { // a
            var v: Node;
            if (sizeof(vroot) == 0) {
                announce eDone, (marked = marked,);
                goto Done;
            } else {
                v = choose(vroot);
                if (!(v in marked)) {
                    marked += (v);
                    vroot = cup(vroot, succ(v));
                } else {
                    vroot -= (v);
                }
                send this, eStep;
            }
        }
    }
    state Done {}
}

Lemma setup {
    invariant root_set: root() is Node && !(default(Node) in rootSet()) &&
        forall (n: Node) :: n in rootSet() == (n == root());
    invariant succ_set: forall (n: Node) :: !(default(Node) in succ(n));
    invariant reachable0: forall (s: set[Node], n: Node) :: n in s ==> rf(s, n);
    invariant reachable1: forall (s: set[Node], t: set[Node], u: set[Node], n: Node) ::
        (forall (k: Node) :: k in u == (k in s || k in t)) &&
        (forall (j: Node, k: Node) :: j in s && k in succ(j) ==> k in s || k in t) ==>
        (n in s || rf(t, n)) == rf(u, n);
    invariant reachable2: forall (s: set[Node], u: set[Node], n: Node, m: Node) :: n in s &&
        (forall (k: Node) :: k in u == (k in s || k in succ(n))) ==> rf(s, m) == rf(u, m);
    invariant reachable3: forall (n: Node) :: !rf(default(set[Node]), n);
    invariant cup_is: forall (a: set[Node], b: set[Node], n: Node) :: n in cup(a, b) == (n in a || n in b);
    invariant cup_set: forall (a: set[Node], b: set[Node]) :: !(default(Node) in cup(a, b));
    invariant rf_ext: forall (a: set[Node], b: set[Node], n: Node) :: (forall (k: Node) :: k in a == k in b) ==>
        rf(a, n) == rf(b, n);
}
// One eStep on its way while Running, none else
Lemma routing {
    invariant step_to: forall (e: eStep, m: machine) :: inflight e && e targets m ==> m is Running;
    invariant stepping: forall (m: Misra) :: m is Running ==> exists (e: eStep) :: inflight e && e targets m;
    invariant step_one: forall (e: eStep, f: eStep, m: machine) :: inflight e && inflight f && e targets m &&
        f targets m ==> e == f;
}
// TypeOK, but for P's types: marked and vroot hold no null, and vroot is empty once Done
Theorem TypeOK {
    invariant type_ok: forall (m: Misra) :: !(m is Start) ==> !(default(Node) in m.marked) &&
        !(default(Node) in m.vroot) && (m is Done ==> sizeof(m.vroot) == 0);
}
// Inv1: the successors of a marked node are marked or in vroot
Theorem Inv1 {
    invariant inv1: forall (m: Misra, n: Node, k: Node) :: !(m is Start) && n in m.marked && k in succ(n) ==>
        k in m.marked || k in m.vroot;
}
// Inv2: marked \cup ReachableFrom(vroot) = ReachableFrom(marked \cup vroot)
Theorem Inv2 {
    invariant inv2: forall (m: Misra, n: Node) :: !(m is Start) ==>
        (n in m.marked || rf(m.vroot, n)) == rf(cup(m.marked, m.vroot), n);
}
// Inv3: Reachable = marked \cup ReachableFrom(vroot)
Theorem Inv3 {
    invariant inv3: forall (m: Misra, n: Node) :: !(m is Start) ==>
        rf(rootSet(), n) == (n in m.marked || rf(m.vroot, n));
}
// PartialCorrectness: once Done, marked = Reachable
Theorem PartialCorrectness {
    invariant done: forall (m: Misra, n: Node) :: m is Done ==> (n in m.marked) == rf(rootSet(), n);
}

// MCReachable.cfg: INVARIANTS TypeOK Inv1 Inv2 Inv3 PartialCorrectness, for 4 nodes of 2 successors each; here any
// graph. PROPERTY Termination is PTst's spec.
Proof MCReachable_cfg {
    prove setup, routing;
    prove TypeOK, Inv1 using setup, routing;
    prove Inv2 using setup, routing, Inv1;
    prove Inv3 using setup, routing, TypeOK, Inv2;
    prove PartialCorrectness using setup, TypeOK, Inv3;
}

// ReachableProofs.tla: Thm1-3 and partial correctness, from Reachable1-3 as above
Proof ReachableProofs_proof {
    prove setup, routing;
    prove TypeOK, Inv1 using setup, routing;
    prove Inv2 using setup, routing, Inv1;
    prove Inv3 using setup, routing, TypeOK, Inv2;
    prove PartialCorrectness using setup, TypeOK, Inv3;
}
