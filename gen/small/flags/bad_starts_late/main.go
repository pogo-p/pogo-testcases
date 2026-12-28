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
	var closed bool
	c := make(chan int)
	end := func() {
		if !closed {
			closed = true
			close(c)
		}
	}
	end()
	closed = false
	end()
	<-ctx.Done()
}
