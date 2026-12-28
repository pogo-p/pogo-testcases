// want: exits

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

	a, b := net.Pipe()
	go func() { <-ctx.Done(); _ = b.Close() }()
	_, _ = a.Write([]byte("x"))
	<-ctx.Done()
}
