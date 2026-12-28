// want: hangs

package main

import (
	"context"
	"net"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c, err := net.Dial("udp", "127.0.0.1:9")
	if err != nil {
		return
	}
	<-ctx.Done()
	l, _ := net.ListenUDP("udp", nil)
	_ = c
	_, _ = l.Read(make([]byte, 1))
}
