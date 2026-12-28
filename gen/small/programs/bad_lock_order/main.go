// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

type books struct{ a, b sync.Mutex }

func (k *books) buyer(ctx context.Context) {
	for ctx.Err() == nil {
		k.a.Lock()
		k.b.Lock()
		k.b.Unlock()
		k.a.Unlock()
	}
}

func (k *books) seller(ctx context.Context) {
	for ctx.Err() == nil {
		k.b.Lock()
		k.a.Lock()
		k.a.Unlock()
		k.b.Unlock()
	}
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	k := &books{}
	var wg sync.WaitGroup
	wg.Go(func() { k.buyer(ctx) })
	wg.Go(func() { k.seller(ctx) })
	wg.Wait()
}
