// MCChangRoberts.cfg's world: a ring of 3 nodes, with any distinct ids and any initiators.
// not reached: Node.Won on eElect do (the winner's own id is the last message)
machine Main {
    start state Init {
        entry { new Node(); new Node(); new Node(); }
    }
}

// PROPERTY Liveness: once a node is a candidate, some node wins
spec Elected observes eElect, eWon {
    start state Quiet {
        on eElect goto Electing;
    }
    hot state Electing {
        ignore eElect;
        on eWon goto Elected;
    }
    state Elected {
        ignore eElect;
        on eWon do { assert false, "two winners"; }
    }
}

test tcChangRoberts [main=Main]: assert Elected in { Main, Node };
