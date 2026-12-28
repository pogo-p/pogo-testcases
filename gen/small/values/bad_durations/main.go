// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
	"time"
)

type config struct{ grace, limit time.Duration }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	c := &config{grace: 10 * time.Second, limit: 5 * time.Second}
	<-sig
	if c.grace > c.limit {
		select {}
	}
}
