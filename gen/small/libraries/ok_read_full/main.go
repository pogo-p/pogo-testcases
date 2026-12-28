// want: exits

package main

import (
	"io"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	r, w := io.Pipe()
	go w.Write([]byte{1, 2})
	b := make([]byte, 2)
	if n, err := io.ReadFull(r, b); n != 2 || err != nil {
		select {}
	}
	<-sig
}
