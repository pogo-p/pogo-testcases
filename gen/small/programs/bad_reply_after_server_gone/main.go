// want: hangs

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
	type req struct {
		v  int
		re chan int
	}
	reqs := make(chan req, 1)
	go func() {
		for {
			select {
			case <-ctx.Done():
				return
			case r := <-reqs:
				r.re <- r.v
			}
		}
	}()
	<-ctx.Done()
	time.Sleep(20 * time.Millisecond)
	r := req{1, make(chan int)}
	reqs <- r
	<-r.re
}
