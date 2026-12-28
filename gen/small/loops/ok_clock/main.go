// want: exits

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
	start := time.Now()
	<-sig
	for time.Since(start) < time.Second {
		time.Sleep(time.Millisecond)
	}
}
