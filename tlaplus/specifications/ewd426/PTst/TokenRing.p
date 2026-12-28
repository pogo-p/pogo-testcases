// TokenRing.cfg's ring, smaller: 3 and 4 nodes, with M = N, any numbering and any start counters
// check: max-steps=600 ints=0..4
// not reached, not counted: Registers.Start on eMove defer (a run starts the registers before the nodes)
event eSize: (n: int);

fun Ring(n: int) {
    var i: int;
    announce eSize, (n = n,);
    new Registers();
    while (i < n) {
        new Node();
        i = i + 1;
    }
}
machine Three { start state Init { entry { Ring(3); } } }
machine Four { start state Init { entry { Ring(4); } } }
init-condition forall (n: Node) :: rank(n) < M() && M() <= rank(pred(leader())) + 1; // M = N

// Stab (<>[]UniqueToken): the ring reaches one token, and then keeps one
spec Stab observes eSize, eSet {
    var size: int;
    var c: map[int, int]; // by rank
    start cold state Init {
        on eSize do (m: (n: int)) {
            size = m.n;
            goto Unstable;
        }
    }
    hot state Unstable {
        on eSet do (m: (n: Node, c: int)) {
            c[rank(m.n)] = m.c;
            if (UniqueToken()) {
                goto Stable;
            }
        }
    }
    cold state Stable {
        on eSet do (m: (n: Node, c: int)) {
            c[rank(m.n)] = m.c;
            assert UniqueToken(), "a second token";
        }
    }
    // the nodes before some i hold c[0], those from i on c[0] - 1, mod M
    fun UniqueToken(): bool {
        var i: int;
        var j: int;
        if (sizeof(c) < size) {
            return false;
        }
        while (i < size && c[i] == c[0]) {
            i = i + 1;
        }
        j = i;
        while (j < size) {
            if (c[j] != (c[0] + M() - 1) % M()) {
                return false;
            }
            j = j + 1;
        }
        return true;
    }
}

test tcThree [main=Three]: assert Stab in { Three, Registers, Node };
test tcFour [main=Four]: assert Stab in { Four, Registers, Node };
