// want: crashes

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	closed := false
	c := make(chan int)
	end := func() {
		if !closed {
			time.Sleep(time.Millisecond)
			closed = true
			close(c)
		}
	}
	go func() { <-ctx.Done(); end() }()
	<-ctx.Done()
	end()
	time.Sleep(10 * time.Millisecond)
}
