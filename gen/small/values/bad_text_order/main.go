// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

type peer struct{ name string }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	p, q := &peer{"b"}, &peer{"a"}
	<-sig
	if q.name < p.name {
		select {}
	}
}
