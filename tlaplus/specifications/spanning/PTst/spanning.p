// APspanning.cfg's world and more: every connected graph of three and four processes
// check: max-steps=200 schedules=10000
event eSize: (n: int);

// connected: dist(i) is a path's length from the root, through a neighbour one closer
pure dist(i: Proc): int;
init-condition dist(root()) == 0;
init-condition forall (i: Proc) :: i != root() ==>
    dist(i) > 0 && exists (k: Proc) :: k in nbrs(i) && dist(k) + 1 == dist(i);

fun Run(n: int) {
    var i: int;
    announce eSize, (n = n,);
    while (i < n) {
        new Proc();
        i = i + 1;
    }
}
machine Three { start state Init { entry { Run(3); } } }
machine Four { start state Init { entry { Run(4); } } }

// Termination: every process but the root comes to have a parent; OneParent: it never changes; SntMsg: only the root
// and processes with a parent send
spec Tree observes eSize, eParent, eMsg {
    var size: int;
    var prnt: map[Proc, Proc];
    start cold state Init {
        on eSize do (m: (n: int)) {
            size = m.n;
            goto Building;
        }
    }
    hot state Building {
        on eParent do (m: (i: Proc, prnt: Proc)) {
            Adopt(m.i, m.prnt);
            if (sizeof(prnt) == size - 1) {
                goto Spanning;
            }
        }
        on eMsg do (m: (from: Proc)) {
            assert m.from == root() || m.from in prnt, "SntMsg";
        }
    }
    cold state Spanning { // another eParent is a second parent
        ignore eMsg;
    }
    fun Adopt(i: Proc, p: Proc) {
        assert !(i in prnt), "OneParent";
        assert i != root() && p != default(Proc), "the root, or no parent";
        prnt[i] = p;
    }
}

test tcThree [main=Three]: assert Tree in { Three, Proc };
test tcFour [main=Four]: assert Tree in { Four, Proc };
