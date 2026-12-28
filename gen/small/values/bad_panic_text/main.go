// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func work() (hard bool) {
	defer func() { hard = recover() == "hard" }()
	panic("hard")
}

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	<-sig
	if work() {
		select {}
	}
}
