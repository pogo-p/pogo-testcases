module

public import Veil

/-!
Leader election in a ring (Chang and Roberts), with the steps of ../search/Ring.p, as ../search/Ring.tla.

- a node's number goes round as the node itself; the first node has the largest number, and they go down along the ring;
- each node takes the messages of its inbox in order, once it knows its next; until then it leaves the others for later;
- a step in which a message stops sends nothing, so it goes before the steps of the nodes after it.
-/

veil module Ring

type node
instantiate tot : TotalOrder node
open TotalOrder

immutable individual all : List node
immutable function after : node → node

-- `none`: your next; `some (false, n)`: the number of `n`; `some (true, n)`: `n` leads
function inbox : node → List (Option (Bool × node))
relation started : node → Bool
individual starting : List node

veil_set_field_representation relation Veil.ArrayAsFinset
veil_set_field_representation function Veil.ArrayAsFinmap

#gen_state

after_init {
  inbox N := []
  started N := false
  starting := all
}

-- the next message of `n` stops there: a smaller number, or the news of its own lead
ghost relation quiet (n : node) :=
  started n ∧ ((inbox n).head?.join = some (true, n) ∨ (((inbox n).head?.join.map Prod.fst) = some false ∧
    (((inbox n).head?.join).getD (true, n)).2 ≠ n ∧ le n (((inbox n).head?.join).getD (true, n)).2))

action sendNext (n : node) {
  require starting.head? = some n
  inbox n := inbox n ++ [none]
  starting := starting.tail
}

action start (n : node) {
  require ¬ started n
  require none ∈ inbox n
  require ∀ k, quiet k → le n k
  started n := true
  inbox n := (inbox n).filter Option.isSome
  inbox (after n) := inbox (after n) ++ [some (false, n)]
}

action pass (n : node) {
  require started n
  require inbox n ≠ []
  require ∀ k, quiet k → le n k
  let stops := quiet n
  let m := ((inbox n).head?.join).getD (false, n)
  inbox n := (inbox n).tail
  if ¬ stops then
    inbox (after n) := inbox (after n) ++ [some (m.1 || m.2 == n, m.2)]
}

-- only the largest number leads
safety [largest_leads] some (true, O) ∈ inbox N → le O N

#gen_spec

-- run.sh sets the sizes
set_option veil.modelChecker.buildOnly true in
#model_check compiled { node := Fin 3 } { all := List.finRange 3, after := fun n => n + 1 }
end Ring
