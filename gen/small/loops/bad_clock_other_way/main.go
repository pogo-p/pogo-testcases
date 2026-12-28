// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	start := time.Now()
	<-sig
	for time.Since(start) >= 0 {
		time.Sleep(time.Millisecond)
	}
}
