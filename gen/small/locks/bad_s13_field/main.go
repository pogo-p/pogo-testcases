// want: hangs

package main

import (
	"context"
	"golang.org/x/sync/semaphore"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	p := &pool{sem: semaphore.NewWeighted(2)}
	for range 4 {
		p.run(ctx)
	}
	<-ctx.Done()
	p.close()
}

type pool struct {
	sem *semaphore.Weighted
	wg  sync.WaitGroup
}

func (p *pool) run(ctx context.Context) {
	if p.sem.Acquire(ctx, 1) != nil {
		return
	}
	p.wg.Go(func() {
		if ctx.Err() == nil {
			return
		}
		p.sem.Release(1)
	})
}
func (p *pool) close() { p.wg.Wait(); p.sem.Acquire(context.Background(), 2) }
func init() {
}
