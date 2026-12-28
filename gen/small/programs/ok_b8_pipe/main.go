// want: exits

package main

import (
	"context"
	"io"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	pr, pw := io.Pipe()
	go func() { <-ctx.Done(); pw.Close() }()
	io.Copy(io.Discard, pr)
}
