// want: hangs

package main

import (
	"os"
	"os/signal"
	"slices"
	"syscall"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	xs := []int{3, 1, 2}
	slices.Sort(xs)
	<-sig
	if xs[0] == 1 {
		select {}
	}
}
