// want: exits

package main

import (
	"os"
	"os/signal"
	"syscall"
)

type key struct {
	a int
	b string
}

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	m := map[key]bool{}
	m[key{1, "x"}] = true
	delete(m, key{1, "x"})
	m[key{1, "y"}] = true
	<-sig
	if m[key{1, "x"}] || len(m) != 1 {
		select {}
	}
}
