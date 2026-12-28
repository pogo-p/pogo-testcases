// TwoPhase.cfg's world: the TM and 3 RMs
machine Main {
    start state Init {
        entry { new TM(); new RM(); new RM(); new RM(); }
    }
}

test tcTwoPhase [main=Main]: { Main, TM, RM };
