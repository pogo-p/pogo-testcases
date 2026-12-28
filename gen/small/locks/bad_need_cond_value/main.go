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
	cc, cancel := context.WithCancelCause(context.Background())
	defer cancel(nil)
	go func() { cancel(io.EOF) }()
	<-ctx.Done()
	if cc.Err() != nil {
		select {}
	}
}
