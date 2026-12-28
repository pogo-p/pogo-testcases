// want: hangs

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
	type w struct {
		wg sync.WaitGroup
		n  int
	}
	var x w
	x.wg.Add(1)
	go func(y w) { y.wg.Done() }(x)
	<-ctx.Done()
	x.wg.Wait()
}
