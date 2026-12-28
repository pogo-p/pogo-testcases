// want: crashes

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
	type conn struct{ n int }
	var c *conn
	<-ctx.Done()
	c.n++
}
