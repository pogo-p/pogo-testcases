// The world of LockHS.cfg: the one machine, its steps checked against Lock's and Peterson's specs
machine Main {
    start state Init {
        entry { new LockHS(); }
    }
}
test tcLockHS [main=Main]: assert LockSpec, PetersonSpec in { Main, LockHS };
