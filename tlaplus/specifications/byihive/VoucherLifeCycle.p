// VoucherLifeCycle.tla as P: a Voucher machine per voucher, its P state TLA's vState[v] (Phantom, Valid, Redeemed,
// Cancelled) and its variable lc TLA's vlcState[v]. Each step is an eStep the voucher sends itself: Issue in Phantom,
// then Transfer, Redeem or Cancel in Valid. Any number of vouchers.

enum LC { INIT, WORKING, DONE }

event eStep;

machine Voucher {
    var lc: LC;

    start state Start {
        entry {
            lc = INIT;
            send this, eStep;
            goto Phantom;
        }
    }
    state Phantom {
        on eStep do { // Issue
            lc = WORKING;
            send this, eStep;
            goto Valid;
        }
    }
    state Valid {
        on eStep do {
            if ($) { // Transfer
                send this, eStep;
            } else if ($) { // Redeem
                lc = DONE;
                goto Redeemed;
            } else { // Cancel
                lc = DONE;
                goto Cancelled;
            }
        }
    }
    state Redeemed { }
    state Cancelled { }
}

Lemma routing {
    invariant step_to: forall (e: eStep, m: machine) :: sent e && e targets m ==> m is Voucher;
    invariant one_step: forall (e1: eStep, e2: eStep, v: Voucher) :: inflight e1 && inflight e2 && e1 targets v &&
        e2 targets v ==> e1 == e2;
    invariant step_live: forall (e: eStep, v: Voucher) :: inflight e && e targets v ==> v is Phantom || v is Valid;
    invariant start_idle: forall (e: eStep, v: Voucher) :: sent e && e targets v ==> !(v is Start);
}
// VTypeOK is P's typing; VConsistent: a voucher's life cycle matches its state
Theorem VConsistent {
    invariant consistent: forall (v: Voucher) :: v is Start || (v.lc == DONE && (v is Redeemed || v is Cancelled)) ||
        (v.lc == INIT && v is Phantom) || (v.lc == WORKING && v is Valid);
}
// VoucherLifeCycle.cfg: INVARIANTS VTypeOK VConsistent, three vouchers; the proof is for any number
Proof VoucherLifeCycle_cfg {
    prove routing, VConsistent;
}
// VoucherLifeCycle_proof.tla: THEOREM VSpec => [](VTypeOK /\ VConsistent)
Proof VoucherLifeCycle_proof {
    prove routing, VConsistent;
}
