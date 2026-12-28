// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

type stats struct{ rate float64 }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	s := &stats{}
	<-sig
	if s.rate == 0 {
		select {}
	}
}
