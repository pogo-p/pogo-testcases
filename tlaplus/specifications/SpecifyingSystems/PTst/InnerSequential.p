// MCInnerSequential.cfg's world: two processors, register {0}, address {0}, values {0, 1}. PROPERTY AlwaysResponds,
// (regFile[p][r].op # "Free") ~> (regFile[p][r].op = "Free"), is spec Responds for the first register to be used and
// Responds2 for the next processor's; DataInvariant's count condition as events show it is spec Registers
// check: exhaustive max-steps=30 ints=0..1

init-condition forall (r: int) :: (r in regs()) == (r == 0);
init-condition forall (a: int) :: (a in adrs()) == (a == 0);
init-condition forall (v: int) :: (v in vals()) == (0 <= v && v <= 1);

machine MC {
    start state Init {
        entry {
            new Mem();
            new Proc();
            new Proc();
            new Port();
            new Port();
        }
    }
}

// a register is issued to only when free, and freed only when busy
spec Registers observes eIssued, eFreed {
    var busy: set[(p: Proc, reg: int)];
    start state Watching {
        on eIssued do (m: (p: Proc, reg: int)) {
            assert !((p = m.p, reg = m.reg) in busy), "a request into a busy register";
            busy += ((p = m.p, reg = m.reg));
        }
        on eFreed do (m: (p: Proc, reg: int)) {
            assert (p = m.p, reg = m.reg) in busy, "a free register freed";
            busy -= ((p = m.p, reg = m.reg));
        }
    }
}

// AlwaysResponds for the first register used
spec Responds observes eIssued, eFreed {
    var p: Proc;
    var reg: int;
    start cold state Idle {
        on eIssued do (m: (p: Proc, reg: int)) {
            if (p == default(Proc)) {
                p = m.p;
                reg = m.reg;
            }
            if (m.p == p && m.reg == reg) {
                goto Busy;
            }
        }
        ignore eFreed;
    }
    hot state Busy {
        ignore eIssued;
        on eFreed do (m: (p: Proc, reg: int)) {
            if (m.p == p && m.reg == reg) {
                goto Idle;
            }
        }
    }
}
// the same for the first register of another processor
spec Responds2 observes eIssued, eFreed {
    var first: Proc;
    var p: Proc;
    var reg: int;
    start cold state Idle {
        on eIssued do (m: (p: Proc, reg: int)) {
            if (first == default(Proc)) {
                first = m.p;
            } else if (p == default(Proc) && m.p != first) {
                p = m.p;
                reg = m.reg;
            }
            if (m.p == p && m.reg == reg) {
                goto Busy;
            }
        }
        ignore eFreed;
    }
    hot state Busy {
        ignore eIssued;
        on eFreed do (m: (p: Proc, reg: int)) {
            if (m.p == p && m.reg == reg) {
                goto Idle;
            }
        }
    }
}

test tcMCInnerSequential [main=MC]: assert Serial, Registers, Responds, Responds2 in { MC, Mem, Proc, Port };
