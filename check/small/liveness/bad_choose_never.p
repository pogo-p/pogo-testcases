// choose(can, must): what is only in the first may be passed over for ever.
// rare
// want: must: proven
// want: may: BUG liveness: Found
event eTry: int; event eFound;
spec Found observes eTry, eFound { start hot state Looks { on eFound goto Done; ignore eTry; } cold state Done { ignore eTry, eFound; } }
fun picks(must: set[int]): int { var all: set[int]; all += (1); all += (2); return choose(all, must); }
fun tries(m: machine, must: set[int]) { var n: int; n = picks(must); announce eTry, n; if (n == 2) { announce eFound; } else { send m, eTry, n; } }
machine Must { var must: set[int]; start state S { entry { must += (2); tries(this, must); } on eTry do { tries(this, must); } } }
machine May { var must: set[int]; start state S { entry { must += (1); tries(this, must); } on eTry do { tries(this, must); } } }
test must [main=Must]: assert Found in { Must };
test may [main=May]: assert Found in { May };
