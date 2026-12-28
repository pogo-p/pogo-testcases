module

public import Veil

/-!
Two-phase commit, `rounds` transactions one after another, with the steps of pogo's
../search/Commit.p, as ../search/Commit.tla.

- each participant, and the coordinator, takes the messages of its inbox in order;
- a step handles one message and sends one; others may move before each further one;
- a participant that learns the decision sends nothing, so it goes before everybody else.
-/

veil module Commit

type node
instantiate tot : TotalOrder node
open TotalOrder

immutable individual all : List node
immutable individual rounds : Nat

relation voted : node → Bool
individual votes : Nat
individual yes : Bool
individual round : Nat
-- `none`: prepare; `some y`: the decision
function toNode : node → List (Option Bool)
individual toCoordinator : List Bool
individual todo : List (node × Option Bool)

veil_set_field_representation relation Veil.ArrayAsFinset
veil_set_field_representation function Veil.ArrayAsFinmap

#gen_state

after_init {
  voted P := false
  votes := 0
  yes := true
  round := 0
  toNode P := []
  toCoordinator := []
  todo := all.map (fun p => (p, none))
}

ghost relation learns (p : node) := (toNode p).head?.join.isSome

action learn (p : node) {
  require learns p
  require ∀ q, learns q → le p q
  voted p := false
  toNode p := (toNode p).tail
}

action send (p : node) {
  require (todo.head?.map Prod.fst) = some p
  require ∀ q, ¬ learns q
  let msg := (todo.head?.map Prod.snd).join
  toNode p := toNode p ++ [msg]
  todo := todo.tail
}

action vote (p : node) (v : Bool) {
  require (toNode p).head? = some none
  require ∀ q, ¬ learns q
  voted p := v
  toNode p := (toNode p).tail
  toCoordinator := toCoordinator ++ [v]
}

action count (first : node) {
  require all.head? = some first
  require todo = []
  require toCoordinator ≠ []
  require ∀ q, ¬ learns q
  let v := toCoordinator.headD false
  let y := yes && v
  toCoordinator := toCoordinator.tail
  if votes + 1 < all.length then
    votes := votes + 1
    yes := y
  else
    let decide := all.map (fun p => (p, some y))
    toNode first := toNode first ++ [some y]
    if round + 1 < rounds then
      votes := 0
      yes := true
      todo := (decide ++ all.map (fun p => (p, none))).tail
    else
      votes := all.length
      yes := y
      todo := decide.tail
    round := round + 1
}

-- no participant that voted no is told to commit
safety [only_yes] (toNode P).head? = some (some true) → voted P

#gen_spec

-- run.sh sets the sizes
set_option veil.modelChecker.buildOnly true in
#model_check compiled { node := Fin 3 } { all := List.finRange 3, rounds := 1 }
end Commit
