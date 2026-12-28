// MCNano{Small,Medium,Large}.cfg's world: two nodes owning a key each, GenesisBalance 3, and 3, 4 or 5 hashes
// check: max-steps=300 schedules=3000 ints=0..5
// not reached, not counted: Hasher.Start on eHash defer (a run starts the hasher first)
init-condition nkeys() == 2 && genesis() == 3;
init-condition hashes() == 3 || hashes() == 4 || hashes() == 5;
init-condition forall (a: Node, b: Node) :: a != b ==> keyOf(a) != keyOf(b);

machine Main {
    start state Init {
        entry {
            new Hasher();
            new Node();
            new Node();
        }
    }
}

// CryptographicInvariant: a confirmed block is signed, over its hash, by its account's key, PublicKeyOf worked out
// down the node's chain as TLA does
spec Signed observes eConfirmed {
    var ledgers: map[machine, map[int, tEntry]];
    start state Watching {
        on eConfirmed do (m: (n: Node, hash: int, e: tEntry)) {
            var h: int;
            var steps: int;
            if (!(m.n in ledgers)) {
                ledgers[m.n] = default(map[int, tEntry]);
            }
            ledgers[m.n][m.hash] = m.e;
            h = m.hash;
            while (ledgers[m.n][h].block.kind != GENESIS && ledgers[m.n][h].block.kind != OPEN) {
                assert ledgers[m.n][h].block.previous in ledgers[m.n], "a block on a missing one";
                h = ledgers[m.n][h].block.previous;
                steps = steps + 1;
                assert steps <= sizeof(ledgers[m.n]), "a chain with a loop";
            }
            assert m.e.signer == ledgers[m.n][h].block.account && m.e.sigHash == m.hash, "a block signed wrong";
        }
    }
}

test tcNano [main = Main]: assert Signed in (union { Main }, { Hasher, Node });
