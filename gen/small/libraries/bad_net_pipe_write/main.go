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

	a, _ := net.Pipe()
	<-ctx.Done()
	_, _ = a.Write([]byte("x"))
}
