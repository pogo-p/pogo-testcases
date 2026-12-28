// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	done := make(chan bool)
	close(done)
	waits := []chan bool{done}
	clear(waits)
	<-sig
	<-waits[0]
}
