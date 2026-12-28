// want: hangs

// signal-dropped registers for SIGTERM, warms up, then serves until the signal.
//
// Bug: the channel has no buffer, so a signal during the warm-up is dropped and the process never stops.
package main

import (
	"log"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	sigs := make(chan os.Signal)
	signal.Notify(sigs, syscall.SIGTERM, syscall.SIGINT)
	warmUp()
	log.Print("serving")
	<-sigs
	log.Print("stopped")
}

func warmUp() { time.Sleep(time.Second) }
