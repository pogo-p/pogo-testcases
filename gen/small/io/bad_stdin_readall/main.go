// want: hangs

package main

import (
	"context"
	"io"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	r, w, _ := os.Pipe()
	<-ctx.Done()
	_, _ = io.ReadAll(r)
	w.Close()
}
