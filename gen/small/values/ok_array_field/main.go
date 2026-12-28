// want: exits

package main

import (
	"os"
	"os/signal"
	"syscall"
)

type slots struct {
	used [20]bool
	stop bool
}

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	s := &slots{stop: true}
	s.used[16] = true
	t := *s
	*s = slots{}
	<-sig
	if s.stop || s.used[16] || !t.stop || !t.used[16] {
		select {}
	}
}
