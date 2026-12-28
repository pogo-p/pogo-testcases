module

public import Veil

/-!
A lock that numbers its grants, and a store that takes no write with an older number than its last, with the steps of pogo's
../search/Lock.p, as ../search/Lock.tla.

- everybody takes the messages of their inbox in order;
- a step handles one message and sends one; others may move before each further one;
- the store sends nothing, so it goes before everybody else; a step of the server that sends nothing goes before the clients' next.
-/

veil module Lock

type client

immutable individual all : List client
immutable individual rounds : Nat

individual waiting : List client
individual held : Bool
individual number : Nat
individual last : Nat
function round : client → Nat
-- `none`: start; `some n`: the lock is yours, with number `n`
function toClient : client → List (Option Nat)
-- `some c`: `c` asks for the lock; `none`: unlock
individual toServer : List (Option client)
individual toStore : List Nat
individual starting : List client
function todo : client → List (Option client)

veil_set_field_representation relation Veil.ArrayAsFinset
veil_set_field_representation function Veil.ArrayAsFinmap

#gen_state

after_init {
  waiting := []
  held := false
  number := 0
  last := 0
  round C := 0
  toClient C := []
  toServer := []
  toStore := []
  starting := all
  todo C := []
}

-- the server's next step sends nothing
ghost relation serverQuiet :=
  toServer ≠ [] ∧ (if (toServer.head?.join).isSome then held = true else waiting = [])

action write {
  require toStore ≠ []
  last := toStore.headD 0
  toStore := toStore.tail
}

action sendStart (c : client) {
  require toStore = []
  require starting.head? = some c
  toClient c := toClient c ++ [none]
  starting := starting.tail
}

action start (c : client) {
  require toStore = []
  require ¬ serverQuiet
  require (toClient c).head? = some none
  toClient c := (toClient c).tail
  toServer := toServer ++ [some c]
}

action work (c : client) {
  require toStore = []
  require ¬ serverQuiet
  require todo c = []
  require ((toClient c).head?.join).isSome
  let n := ((toClient c).head?.join).getD 0
  toClient c := (toClient c).tail
  toStore := toStore ++ [n]
  todo c := if round c + 1 < rounds then [none, some c] else [none]
  round c := round c + 1
}

action send (c : client) {
  require toStore = []
  require todo c ≠ []
  toServer := toServer ++ [(todo c).head?.join]
  todo c := (todo c).tail
}

action enqueue (c : client) {
  require toStore = []
  require toServer.head? = some (some c)
  toServer := toServer.tail
  if held then
    waiting := waiting ++ [c]
  else
    held := true
    toClient c := toClient c ++ [some (number + 1)]
    number := number + 1
}

action release {
  require toStore = []
  require toServer.head? = some none
  require waiting = []
  toServer := toServer.tail
  held := false
}

action passOn (c : client) {
  require toStore = []
  require toServer.head? = some none
  require waiting.head? = some c
  toServer := toServer.tail
  waiting := waiting.tail
  toClient c := toClient c ++ [some (number + 1)]
  number := number + 1
}

-- the store is sent no old write
safety [fenced] toStore ≠ [] → toStore.headD 0 > last

#gen_spec

-- run.sh sets the sizes
set_option veil.modelChecker.buildOnly true in
#model_check compiled { client := Fin 3 } { all := List.finRange 3, rounds := 1 }
end Lock
