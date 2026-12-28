// VoucherLifeCycle.cfg's world: three vouchers, and one
// check: exhaustive max-steps=200

fun Run(n: int) {
    var i: int;
    while (i < n) {
        new Voucher();
        i = i + 1;
    }
}
machine One { start state Init { entry { Run(1); } } }
machine Three { start state Init { entry { Run(3); } } }

test tcOne [main = One]: (union { One }, { Voucher });
test tcThree [main = Three]: (union { Three }, { Voucher });
