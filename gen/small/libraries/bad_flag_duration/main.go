// want: hangs

package main

import (
	"flag"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	var grace time.Duration
	flag.DurationVar(&grace, "grace", time.Second, "")
	flag.Parse()
	<-sig
	if grace > 0 {
		select {}
	}
}
