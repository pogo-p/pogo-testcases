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
	<-sig
	for {
		_, err := os.Stat("/a")
		if err != nil {
			time.Sleep(time.Millisecond)
			continue
		}
		if err != nil { // can not be
			return
		}
		time.Sleep(time.Millisecond)
	}
}
