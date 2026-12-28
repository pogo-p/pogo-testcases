// want: exits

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
	gs := map[string][]func(){}
	var wg sync.WaitGroup
	for _, k := range []string{"a", "b"} {
		c, cancel := context.WithCancel(context.Background())
		gs[k] = append(gs[k], cancel)
		wg.Go(func() { <-c.Done() })
	}
	<-ctx.Done()
	for _, fs := range gs {
		for _, f := range fs {
			f()
		}
	}
	wg.Wait()
}
