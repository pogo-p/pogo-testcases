// want: exits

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
	type req struct {
		v  int
		re chan int
	}
	reqs := make(chan req)
	go func() {
		for r := range reqs {
			r.re <- r.v
		}
	}()
	<-ctx.Done()
	r := req{1, make(chan int)}
	reqs <- r
	<-r.re
	close(reqs)
}
