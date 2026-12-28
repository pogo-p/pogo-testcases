// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
	"time"
)

var on bool

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	done := make(chan int)
	go func() {
		for {
			time.Sleep(time.Millisecond)
			if !on {
				continue
			}
			done <- 1
		}
	}()
	<-sig
	<-done // never comes
}
