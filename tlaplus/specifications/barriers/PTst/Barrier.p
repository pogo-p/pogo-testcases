// Barrier.cfg's world with 3 processes, not 6: the barrier and the processes going round it
machine Main {
    start state Init {
        entry { new Barrier(); new Proc(); new Proc(); new Proc(); }
    }
}

// Liveness, as TLA has none (no fairness): the barrier keeps opening
spec Opens observes eArrive, eOpen {
    start cold state Quiet {
        on eArrive goto Waiting;
        ignore eOpen;
    }
    hot state Waiting {
        ignore eArrive;
        on eOpen goto Quiet;
    }
}

test tcBarrier [main=Main]: assert BarrierProperty, Opens in { Main, Barrier, Proc };
