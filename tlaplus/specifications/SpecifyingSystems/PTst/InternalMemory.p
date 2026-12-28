// MCInternalMemory.cfg's and MCLiveInternalMemory.cfg's world: two processors, addresses {0, 1, 2}, values {0, 1}.
// TypeInvariant as replies show it is spec Replies; LivenessProperty, (ctl[p] = "busy") ~> (ctl[p] = "rdy"), is
// spec Responds, hot while the first processor to ask waits, and Responds2 for the second
// check: exhaustive max-steps=24 ints=0..3

init-condition forall (a: int) :: (a in adrs()) == (0 <= a && a <= 2);
init-condition forall (v: int) :: (v in vals()) == (0 <= v && v <= 1);

machine MC {
    start state Init {
        entry {
            new Memory();
            new Proc();
            new Proc();
        }
    }
}

// A reply answers its processor's one request: NoVal for a write, a value of Val for a read
spec Replies observes eSend, eReply {
    var asked: map[Proc, tReq];
    start state Watching {
        on eSend do (m: (p: Proc, req: tReq)) {
            assert !(m.p in asked), "a second request before the reply";
            assert m.req.adr in adrs() && (m.req.wr ==> m.req.val in vals()), "a request not in MReq";
            asked[m.p] = m.req;
        }
        on eReply do (m: (p: Proc, val: int)) {
            assert m.p in asked, "a reply to no request";
            assert (asked[m.p].wr && m.val == noVal()) || (!asked[m.p].wr && m.val in vals()), "a reply not in Val";
            asked -= (m.p);
        }
    }
}

// LivenessProperty for one processor: once it asks, it is answered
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

test tcMCInternalMemory [main=MC]: assert Replies in { MC, Memory, Proc };
test tcMCLiveInternalMemory [main=MC]: assert Replies, Responds, Responds2 in { MC, Memory, Proc };
