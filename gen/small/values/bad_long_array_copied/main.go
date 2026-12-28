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
	var a [20]bool
	a[18] = true
	b := a
	<-sig
	if b[18] {
		select {}
	}
}
