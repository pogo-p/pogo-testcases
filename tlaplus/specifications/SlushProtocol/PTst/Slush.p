// The cfgs' worlds: three nodes (SlushSmall, SlushMedium) and four (SlushLarge), any sample size below the other
// nodes' count, threshold and rounds in ints
// check: max-steps=400 schedules=20000 ints=0..4
// not reached, not counted: Node.Start on eAssign, eQuery defer (a node starts before the client)

fun Run(n: int) {
    var i: int;
    while (i < n) {
        new Node();
        i = i + 1;
    }
    new Client();
}
machine Three { start state Init { entry { Run(3); } } }
machine Four { start state Init { entry { Run(4); } } }

// Each tally counts one answer from each of K other nodes and flips by the threshold, Red first; rounds go up by one
// to SlushIterationCount
spec Tallies observes eTally {
    var rounds: map[Node, int];
    start state Watching {
        on eTally do (m: (n: Node, round: int, sample: set[machine], was: Color, red: int, blue: int, color: Color)) {
            var last: int;
            if (m.n in rounds) {
                last = rounds[m.n];
            }
            assert m.round == last + 1 && m.round <= Iter(), "a round skipped, repeated or past the count";
            rounds[m.n] = m.round;
            assert !(m.n in m.sample) && sizeof(m.sample) == K(), "a sample of the wrong nodes";
            assert m.red + m.blue == K(), "answers miscounted";
            assert m.was != None, "a tally before the node had a colour";
            if (m.red >= T()) {
                assert m.color == Red, "red past the threshold, not flipped";
            } else if (m.blue >= T()) {
                assert m.color == Blue, "blue past the threshold, not flipped";
            } else {
                assert m.color == m.was, "flipped below the threshold";
            }
        }
    }
}

// Termination (Slush.tla's, checked by no cfg): every node gets a colour and finishes its rounds
spec Termination observes eFinished {
    var done: set[Node];
    start hot state Running {
        on eFinished do (m: (n: Node)) {
            assert !(m.n in done), "a node finished twice";
            done += (m.n);
            if (sizeof(done) == sizeof(nodes())) {
                goto Finished;
            }
        }
    }
    cold state Finished {
        on eFinished do {
            assert false, "a node finished twice";
        }
    }
}

test tcThree [main=Three]: assert Tallies, Termination in { Three, Node, Client };
test tcFour [main=Four]: assert Tallies, Termination in { Four, Node, Client };
