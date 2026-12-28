// want: exits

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
	l.SetReadDeadline(time.Now().Add(time.Millisecond))
	l.Read(make([]byte, 1))
	l.SetReadDeadline(time.Time{})
	<-ctx.Done()
	l.Close()
	l.Read(make([]byte, 1))
}
