// want: hangs

package main

import (
	"context"
	"net"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	l, err := net.ListenUDP("udp", nil)
	if err != nil {
		return
	}
	_ = l.SetReadDeadline(time.Now().Add(time.Millisecond))
	_, _ = l.Read(make([]byte, 1))
	_ = l.SetReadDeadline(time.Time{})
	<-ctx.Done()
	_, _ = l.Read(make([]byte, 1))
}
