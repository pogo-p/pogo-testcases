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
	var wg sync.WaitGroup
	var a, b, c sync.Mutex
	take := func(x, y *sync.Mutex) {
		for ctx.Err() == nil {
			x.Lock()
			y.Lock()
			y.Unlock()
			x.Unlock()
		}
	}
	wg.Go(func() { take(&a, &b) })
	wg.Go(func() { take(&b, &c) })
	wg.Go(func() { take(&c, &a) })
	wg.Wait()
}
