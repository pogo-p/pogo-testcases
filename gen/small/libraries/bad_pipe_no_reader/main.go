// want: hangs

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

	_, w := io.Pipe()
	<-ctx.Done()
	_, _ = w.Write([]byte("x"))
}
