// The MC cfgs' world: two nodes and two values; and three nodes
// check: max-steps=400 schedules=3000 ints=0..2
// not reached, not counted: Home.Start on eReq defer (a run starts the home first)
init-condition ndata() == 2;

fun Run(n: int) {
    var i: int;
    new Home();
    while (i < n) {
        new Cache();
        i = i + 1;
    }
}
machine Two { start state Init { entry { Run(2); } } }
machine Three { start state Init { entry { Run(3); } } }

// Coherence and DataProp's copies, as caches get and give up copies
spec Coherent observes eInit, eStore, eCopy, eDrop {
    var copies: map[Cache, bool]; // the caches with a copy: exclusive or not
    var aux: int;
    start state Watching {
        on eInit do (m: (val: int)) {
            aux = m.val;
        }
        on eStore do (m: (val: int)) {
            aux = m.val;
        }
        on eCopy do (m: (c: Cache, excl: bool, val: int)) {
            var d: Cache;
            assert m.val == aux, "a copy of a stale value";
            foreach (d in keys(copies)) {
                assert d == m.c || (!m.excl && !copies[d]), "two copies, one exclusive";
            }
            copies[m.c] = m.excl;
        }
        on eDrop do (m: (c: Cache)) {
            copies -= (m.c);
        }
    }
}

test tcMC [main=Two]: assert Coherent, Latest in { Two, Home, Cache };
test tcThree [main=Three]: assert Coherent, Latest in { Three, Home, Cache };
