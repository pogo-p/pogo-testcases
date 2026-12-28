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
	_, w, err := os.Pipe()
	if err != nil {
		return
	}
	<-sig
	w.Write(make([]byte, 1<<20)) // nobody reads
}
