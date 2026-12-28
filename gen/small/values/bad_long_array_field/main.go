// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

type slots struct {
	used [20]bool
	stop bool
}

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	s := &slots{}
	s.used[16] = true
	<-sig
	if !s.stop && s.used[16] {
		select {}
	}
}
