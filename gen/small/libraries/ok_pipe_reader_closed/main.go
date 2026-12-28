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
	go func() { <-ctx.Done(); _ = r.Close() }()
	_, _ = w.Write([]byte("x"))
}
