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
	running := true
	c := make(chan int)
	end := func() {
		if running {
			close(c)
			running = false
		}
	}
	<-ctx.Done()
	p := &running
	end()
	*p = true
	end()
}
