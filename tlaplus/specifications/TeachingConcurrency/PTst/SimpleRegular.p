// SimpleRegular.cfg's world with 3 processes for its 8, and any left neighbours
// check: exhaustive
machine Main {
    start state Init {
        entry {
            new Proc(); new Proc(); new Proc();
            new Reg(); new Reg(); new Reg();
        }
    }
}

// Termination, and PCorrect on what was read: all 3 processes finish, and one of them read a 1
spec Termination observes eValue {
    var done: int;
    var one: bool;
    start hot state Running {
        on eValue do (m: (val: int)) {
            done = done + 1;
            one = one || m.val == 1;
            if (done == 3) {
                assert one, "all done and no y is 1";
                goto AllDone;
            }
        }
    }
    state AllDone {}
}

test tcSimpleRegular [main=Main]: assert Termination in { Main, Proc, Reg };
