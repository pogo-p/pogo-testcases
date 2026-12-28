// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
	"time"
)

type job struct{ due time.Time }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	j := &job{}
	<-sig
	for j.due.IsZero() { // nobody sets it
		time.Sleep(time.Millisecond)
	}
}
