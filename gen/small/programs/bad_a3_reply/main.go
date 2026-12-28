// want: hangs, rarely

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	reqs := make(chan req)
	var wg sync.WaitGroup
	wg.Go(func() {
		for {
			select {
			case r := <-reqs:
				r.reply <- 1
			case <-ctx.Done():
				return
			}
		}
	})
	ask := func() bool {
		r := req{make(chan int)}
		select {
		case reqs <- r:
		case <-ctx.Done():
			return false
		}
		select {
		case <-r.reply:
			return true
		case <-ctx.Done():
			return false
		}
	}
	for ask() {
	}
	wg.Wait()
}

type req struct{ reply chan int }

func init() {
}
