// want: hangs

package main

import (
	"net"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	l, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return
	}
	c, err := net.Dial("tcp", l.Addr().String())
	if err != nil {
		return
	}
	<-sig
	b := make([]byte, 1<<20)
	for range 100 { // nobody reads
		if _, err := c.Write(b); err != nil {
			return
		}
	}
}
