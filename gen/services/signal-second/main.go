// want: hangs

// signal-second stops gracefully on the first signal and at once on the second.
//
// Bug: the flush can hang, so one signal alone may not end the process. A second one does.
package main

import (
	"log"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	sigs := make(chan os.Signal, 2)
	signal.Notify(sigs, syscall.SIGTERM, syscall.SIGINT)
	<-sigs
	go func() {
		<-sigs
		log.Print("second signal: not waiting")
		os.Exit(1)
	}()
	flush()
	log.Print("stopped")
}

// flush writes to a disk that no longer answers.
func flush() { select {} }
