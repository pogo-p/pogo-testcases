// PrintValues.tla as P: an ASSUME that prints two values with TLC's Print, a record field plus 3 and a record after
// EXCEPT. A Printer machine computes and prints them; the proof states what they are.

type tRecord = (game: string, player: string, homers: int);

machine Printer {
    var cats: int;
    var record: tRecord;
    start state Start {
        entry {
            var pets: (cat: int, dog: string);
            pets = (cat = 1, dog = "d");
            cats = pets.cat + 3;
            print format("Three more cats: {0}", cats);
            record = (game = "baseball", player = "Marris", homers = 61);
            record.player = "McGuire"; // EXCEPT !.player = "McGuire", !.homers = @+9
            record.homers = record.homers + 9;
            print format("Here's a record: {0}", record);
            goto Done;
        }
    }
    state Done {}
}

Theorem Printed {
    invariant shown: forall (p: Printer) :: p is Done ==>
        p.cats == 4 && p.record == (game = "baseball", player = "McGuire", homers = 70);
}

// PrintValues.cfg: no fields; TLC evaluates the ASSUME, printing as it goes
Proof PrintValues_cfg {
    prove Printed;
}
