// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	var on [3]bool
	on[len(os.Args)%3] = true // 1
	<-sig
	if on[1] {
		select {}
	}
}
