// want: hangs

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
	var head [1]byte
	f, err := os.Open("/etc/passwd")
	if err != nil {
		return
	}
	io.ReadFull(f, head[:])
	<-sig
	if head[0] != 0 {
		select {}
	}
}
