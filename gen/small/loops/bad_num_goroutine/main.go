// want: hangs

package main

import (
	"os"
	"os/signal"
	"runtime"
	"syscall"
	"time"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	in := make(chan int)
	go func() { <-in }() // nobody sends
	<-sig
	signal.Stop(sig)
	for runtime.NumGoroutine() > 2 { // main, os/signal's own, and that one
		time.Sleep(time.Millisecond)
	}
	for runtime.NumGoroutine() > 1 {
		time.Sleep(time.Millisecond)
	}
}
