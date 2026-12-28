// want: exits

package main

import (
	"os"
	"os/signal"
	"syscall"
	"time"
)

type config struct{ every, most time.Duration }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	c := &config{every: 5 * time.Millisecond, most: time.Minute}
	<-sig
	if c.every > c.most || c.every <= 0 || c.most < -time.Hour {
		select {}
	}
}
