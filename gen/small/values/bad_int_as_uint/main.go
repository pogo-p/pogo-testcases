// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func find() int { return -1 }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	i := find()
	<-sig
	if uint(i) > 10 {
		select {}
	}
}
