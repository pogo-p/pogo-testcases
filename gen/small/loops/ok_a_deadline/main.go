// want: exits

package main

import (
	"context"
	"net"
	"os/signal"
	"syscall"
	"time"
)

var done bool

func spin() int {
	n := 0
	for !done {
		n++
	}
	return n
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	l, err := net.ListenUDP("udp", nil)
	if err != nil {
		return
	}
	read := func() { _, _ = l.Read(make([]byte, 1)) }
	<-ctx.Done()
	_ = l.SetReadDeadline(time.Now().Add(1))
	read()
}
