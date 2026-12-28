// SimpleMath.tla as P: its ASSUMEs, the book's warm-up in logic and sets. The two about booleans are theorems; a
// Sets machine builds the finite sets, P having no set literals, and asserts each set ASSUME.
// P differs: CONSTANTS a..g, model values, are enum Val. {a, b} \in {{a, b}, c, {d, e}} mixes a set and a model value,
// which P's types can't: the set of sets here leaves c out. SomeSets' S = S \cap T is written as each element of S
// being in T too, for any sets of Val, not just SUBSET {a, b, c, d, e}.

enum Val { a, b, c, d, e, f, g }

// {1, 2, 2, 3, 3, 3} = {3, 1, 1, 2}
fun Repeats(): bool {
    var l: set[int];
    var r: set[int];
    l += (1); l += (2); l += (2); l += (3); l += (3); l += (3);
    r += (3); r += (1); r += (1); r += (2);
    return l == r;
}

// {1, 2} \cup {2, 3, 4} = {5, 4, 3, 2, 1} \cap {1, 2, 3, 4}
fun CupCap(): bool {
    var x: int;
    var cup: set[int];
    var big: set[int];
    var four: set[int];
    var cap: set[int];
    cup += (1); cup += (2);
    cup += (2); cup += (3); cup += (4);
    big += (5); big += (4); big += (3); big += (2); big += (1);
    four += (1); four += (2); four += (3); four += (4);
    foreach (x in big) {
        if (x in four) {
            cap += (x);
        }
    }
    return cup == cap;
}

// {1, 3} \subseteq {3, 2, 1}
fun Subset(): bool {
    var x: int;
    var s: set[int];
    var t: set[int];
    s += (1); s += (3);
    t += (3); t += (2); t += (1);
    foreach (x in s) {
        if (!(x in t)) {
            return false;
        }
    }
    return true;
}

// {a, b, c} \ {c} = {a, b}
fun Minus(): bool {
    var abc: set[Val];
    var ab: set[Val];
    abc += (a); abc += (b); abc += (c);
    abc -= (c);
    ab += (a); ab += (b);
    return abc == ab;
}

// {a, b} \in {{a, b}, {d, e}}
fun Member(): bool {
    var ab: set[Val];
    var de: set[Val];
    var family: set[set[Val]];
    ab += (a); ab += (b);
    de += (d); de += (e);
    family += (ab); family += (de);
    return ab in family;
}

machine Sets {
    start state Start {
        entry {
            assert Repeats() && CupCap() && Subset() && Minus() && Member(), "a set ASSUME";
            goto Done;
        }
    }
    state Done {}
}

Theorem Logic {
    invariant implies: forall (F: bool, G: bool) :: (F ==> G) == (!F || G);
    invariant not_and: !(forall (F: bool, G: bool) :: (F || G) ==> (F && G));
}
Theorem SomeSets {
    invariant subset_meet: forall (S: set[Val], T: set[Val]) ::
        (forall (x: Val) :: x in S ==> x in T) == (forall (x: Val) :: (x in S) == (x in S && x in T));
}

// SimpleMath.cfg: the ASSUMEs, the set ones as Sets' assert; CONSTANTS a..g are model values
Proof SimpleMath_cfg {
    prove Logic, SomeSets;
}
