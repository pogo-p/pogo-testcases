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
	unreg := make(chan chan int)
	c := make(chan int)
	go func() {
		for x := range unreg {
			close(x)
		}
	}()
	<-ctx.Done()
	unreg <- c
	unreg <- c
	time.Sleep(50 * time.Millisecond)
}
