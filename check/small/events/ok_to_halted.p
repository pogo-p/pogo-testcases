// What is sent to a machine that has halted is lost, without an error.
// want: one: proven
event eGo;
machine Gone { start state S { entry { raise halt; } } }
machine M { start state S { entry { send new Gone(), eGo; } } }
test one [main=M]: { M, Gone };
