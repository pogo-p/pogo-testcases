// The world of Peterson.cfg: two processes, a flag each and the turn
machine Main {
    start state Init {
        entry {
            new Proc(); new Proc();
            new Flag(); new Flag();
            new Turn();
        }
    }
}
test tcPeterson [main=Main]: assert LockSpec in { Main, Proc, Flag, Turn };
