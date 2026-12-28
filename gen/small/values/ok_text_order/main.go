// want: exits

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
	xs := []string{"b", "", "ab", "a"}
	slices.Sort(xs)
	<-sig
	if xs[0] != "" || xs[1] != "a" || xs[3] != "b" || xs[1] > xs[2] {
		select {}
	}
}
