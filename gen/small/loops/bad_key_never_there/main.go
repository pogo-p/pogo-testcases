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
	m := map[int]bool{1: true}
	<-sig
	for {
		for k := range m {
			if k == 5 { // never
				return
			}
		}
		time.Sleep(time.Millisecond)
	}
}
