// TCommit.cfg's world: 3 RMs, and the registry
machine Main {
    start state Init {
        entry { new Registry(); new RM(); new RM(); new RM(); }
    }
}

test tcTCommit [main=Main]: { Main, Registry, RM };
