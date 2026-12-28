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
	closed := false
	c := make(chan int)
	p := &closed
	end := func() {
		if !closed {
			closed = true
			close(c)
		}
	}
	<-ctx.Done()
	end()
	*p = false
	end()
}
