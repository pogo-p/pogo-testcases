// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

type key struct{ a, b int }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	m := map[key]bool{}
	m[key{1, 2}] = true
	<-sig
	if m[key{1, 2}] {
		select {}
	}
}
