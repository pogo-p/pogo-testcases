// MCParReach.cfg's world, smaller: every graph of up to 3 nodes, one or two processes
// check: exhaustive max-steps=60 ints=0..3
// not reached, not counted: Store.Start on ePick defer (a run starts the store before the processes)
event eProcs: (n: int); // how many processes there are

// reach(n) is just the nodes with a path from the root: dist(n) is the path's length, one more than a neighbour's
// (0 off the paths, so each graph has one table)
pure dist(n: int): int;
init-condition dist(root()) == 0;
init-condition forall (n: int) :: reach(n) && n != root() ==>
    node(n) && exists (m: int) :: node(m) && reach(m) && edge(m, n) && dist(m) + 1 == dist(n);
init-condition forall (m: int, n: int) :: reach(m) && edge(m, n) && n != root() ==> dist(n) <= dist(m) + 1;
init-condition forall (n: int) :: !reach(n) ==> dist(n) == 0;

fun Run(n: int) {
    var i: int;
    new Store();
    announce eProcs, (n = n,);
    while (i < n) {
        new Proc();
        i = i + 1;
    }
}
machine One { start state Init { entry { Run(1); } } }
machine Two { start state Init { entry { Run(2); } } }

// Termination, and PartialCorrectness as it is in Reachable: once all are done, marked = Reachable
spec Correct observes eProcs, eMarked, eEmpty {
    var procs: int;
    var marked: set[int];
    start cold state Init {
        on eProcs do (m: (n: int)) {
            procs = m.n;
            goto Running;
        }
    }
    hot state Running {
        on eMarked do (m: (u: int, fresh: bool)) {
            if (m.fresh) {
                marked += (m.u);
            }
        }
        on eEmpty do {
            var n: int;
            procs = procs - 1;
            if (procs == 0) {
                while (n < nodes()) {
                    assert reach(n) == (n in marked), format("marked is not Reachable at node {0}", n);
                    n = n + 1;
                }
                goto Finished;
            }
        }
    }
    cold state Finished {}
}

test tcOne [main=One]: assert Correct in { One, Store, Proc };
test tcTwo [main=Two]: assert Correct in { Two, Store, Proc };