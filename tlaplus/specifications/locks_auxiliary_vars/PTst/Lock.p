// The world of Lock.cfg: two processes
machine Main {
    start state Init {
        entry { new Proc(); new Proc(); new Lock(); }
    }
}
test tcLock [main=Main]: { Main, Proc, Lock };
