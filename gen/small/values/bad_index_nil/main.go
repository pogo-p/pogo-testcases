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
	done := make(chan struct{})
	close(done)
	chs := [3]chan struct{}{nil, done, nil}
	i := len(os.Args) + 1
	<-sig
	<-chs[i%3] // 2: nil, for ever
}
