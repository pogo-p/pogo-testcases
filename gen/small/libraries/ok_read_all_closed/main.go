// want: exits

package main

import (
	"context"
	"io"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()

	r, w := io.Pipe()
	done := make(chan struct{})
	go func() { defer close(done); _, _ = io.ReadAll(r) }()
	_, _ = w.Write([]byte("x"))
	<-ctx.Done()
	_ = w.Close()
	<-done
}
