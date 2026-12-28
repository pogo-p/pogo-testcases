// VoucherIssue.cfg's world: three holders, issuers and vouchers in TLC; here one or two of each (one is exhaustive in
// 2401 states, two in 1.5 million)
// check: schedules=2000

fun Run(n: int) {
    var i: int;
    new VTP();
    while (i < n) {
        new Holder();
        new Issuer();
        new Voucher();
        i = i + 1;
    }
}
machine One { start state Init { entry { Run(1); } } }
machine Two { start state Init { entry { Run(2); } } }

// VTPConsistent, for any two participants: none ends committed while another ends aborted
spec Consistent observes eOutcome {
    var commits: int;
    var aborts: int;
    start state Watching {
        on eOutcome do (m: (p: machine, commit: bool)) {
            if (m.commit) {
                commits = commits + 1;
            } else {
                aborts = aborts + 1;
            }
            assert commits == 0 || aborts == 0, "one participant committed and another aborted";
        }
    }
}

test tcOne [main = One]: assert Consistent, VSpec in (union { One }, { VTP, Holder, Issuer, Voucher });
test tcTwo [main = Two]: assert Consistent, VSpec in (union { Two }, { VTP, Holder, Issuer, Voucher });
