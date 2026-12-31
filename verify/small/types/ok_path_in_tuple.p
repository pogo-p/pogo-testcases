// A tuple with a map of an abstract type, from a pure function without a body, is stored in one step and read in an invariant.
// verify: timeout=20s
type tState;
pure bad(s: tState): bool;
pure path(): (n: int, at: map[int, tState]);
axiom path().n >= 0 && bad(path().at[path().n]);
axiom forall (i: int) :: 0 <= i && i <= path().n ==> i in path().at;
machine Search {
  var t: int;
  var p: (n: int, at: map[int, tState]);
  start state Begin { entry { p = path(); goto Walking; } }
  state Walking { }
}
init-condition forall (s: Search) :: s.t == 0;
Lemma zero { invariant begin: forall (s: Search) :: s.t == 0; }
Lemma ends { invariant end: forall (s: Search) :: s is Walking ==> bad(s.p.at[s.p.n + s.t]); }
Proof { prove zero; prove ends using zero; }
