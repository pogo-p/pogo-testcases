// MC_spanning.cfg's world: processes 1, 2 and 3, edges <<1, 2>> and <<1, 3>>. Without TypeOK, which fails here as
// it does in the proof
// check: exhaustive max-steps=100 ints=0..3
machine Main {
    start state Init {
        entry { new Proc(); new Proc(); new Proc(); }
    }
}

// Termination: 2 and 3 come to have a parent; OneParent: it never changes; SntMsg: only the root and processes with
// a parent send
spec Tree observes eParent, eMsg {
    var prnt: map[Proc, Proc];
    start hot state Building {
        on eParent do (m: (i: Proc, prnt: Proc)) {
            assert !(m.i in prnt), "OneParent";
            assert m.i != root() && m.prnt != default(Proc), "the root, or no parent";
            prnt[m.i] = m.prnt;
            if (sizeof(prnt) == 2) {
                goto Spanning;
            }
        }
        on eMsg do (m: (from: Proc)) {
            assert m.from == root() || m.from in prnt, "SntMsg";
        }
    }
    cold state Spanning { // another eParent is a second parent; 2 and 3 have no neighbours to send to
    }
}

test tcMCSpanning [main=Main]: assert Tree in { Main, Proc };
