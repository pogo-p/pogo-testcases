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
	var a, z sync.WaitGroup
	a.Add(1)
	<-ctx.Done()
	for _, w := range []*sync.WaitGroup{&a, &z} {
		defer w.Wait()
	}
}
