// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	reqs := make(chan chan int)
	go func() {
		for r := range reqs {
			r <- 1
		}
	}()
	r := make(chan int)
	reqs <- r
	<-r
	close(reqs)
	<-ctx.Done()
}
