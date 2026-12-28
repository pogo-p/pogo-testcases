// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	q := make(chan func(), 2)
	q <- func() {}
	q <- func() { select {} }
	<-ctx.Done()
	close(q)
	for f := range q {
		f()
	}
}
