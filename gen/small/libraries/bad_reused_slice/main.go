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
	done := make(chan struct{})
	close(done)
	chs := []chan struct{}{done, nil}
	slices.Reverse(chs)
	<-sig
	<-chs[0]
}
