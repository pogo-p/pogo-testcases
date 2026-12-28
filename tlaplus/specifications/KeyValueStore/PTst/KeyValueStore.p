// The MCKVSSafety*.cfg worlds: 2 keys and 2 values, 3 and 3, 3 and 2, each with 2 or 3 transactions
// check: max-steps=300 schedules=2000 ints=0..3
// not reached, not counted: Store.Start on eOpen defer (a run starts the store first)
init-condition (nkeys() == 2 && nvals() == 2) || (nkeys() == 3 && nvals() == 3) || (nkeys() == 3 && nvals() == 2);

fun Run(n: int) {
    var i: int;
    new Store();
    while (i < n) {
        new Tx();
        i = i + 1;
    }
}
machine Two { start state Init { entry { Run(2); } } }
machine Three { start state Init { entry { Run(3); } } }

test tcTwo [main=Two]: assert FirstCommitter in { Two, Store, Tx };
test tcThree [main=Three]: assert FirstCommitter in { Three, Store, Tx };
