// want: hangs

package main

import (
	"context"
	"net"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()

	l, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return
	}
	done := make(chan struct{})
	go func() { defer close(done); _, _ = l.Accept() }()
	<-ctx.Done()
	<-done
	_ = l.Close()
}
