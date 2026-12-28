// MCWriteThroughCache.cfg's and MCLiveWriteThroughCache.cfg's world: two processors, address {0}, values {0, 1},
// QLen = 1, and 2, which the README's exercise 5 (MemQRd reading wmem) needs to go wrong. LM_Inner_ISpec is spec
// ISpec; LM_Inner_Liveness (each busy processor's Do and Rsp happen) is spec Responds, hot while the first processor to
// ask waits, and Responds2 for the second
// check: exhaustive max-steps=28 ints=0..2

init-condition forall (a: int) :: (a in adrs()) == (a == 0);
init-condition forall (v: int) :: (v in vals()) == (0 <= v && v <= 1);
init-condition 1 <= qlen() && qlen() <= 2;

machine MC {
    start state Init {
        entry {
            new Bus();
            new Proc();
            new Proc();
        }
    }
}

// LM_Inner_Liveness for one processor: once it asks, it is answered
spec Responds observes eSend, eReply {
    var p: Proc;
    start cold state Idle {
        on eSend do (m: (p: Proc, req: tReq)) {
            if (p == default(Proc)) {
                p = m.p;
            }
            if (m.p == p) {
                goto Waiting;
            }
        }
        ignore eReply;
    }
    hot state Waiting {
        ignore eSend;
        on eReply do (m: (p: Proc, val: int)) {
            if (m.p == p) {
                goto Idle;
            }
        }
    }
}
// the same for the second processor to ask
spec Responds2 observes eSend, eReply {
    var first: Proc;
    var p: Proc;
    start cold state Idle {
        on eSend do (m: (p: Proc, req: tReq)) {
            if (first == default(Proc)) {
                first = m.p;
            } else if (p == default(Proc) && m.p != first) {
                p = m.p;
            }
            if (m.p == p) {
                goto Waiting;
            }
        }
        ignore eReply;
    }
    hot state Waiting {
        ignore eSend;
        on eReply do (m: (p: Proc, val: int)) {
            if (m.p == p) {
                goto Idle;
            }
        }
    }
}

test tcMCWriteThroughCache [main=MC]: assert ISpec in { MC, Bus, Proc };
test tcMCLiveWriteThroughCache [main=MC]: assert ISpec, Responds, Responds2 in { MC, Bus, Proc };
