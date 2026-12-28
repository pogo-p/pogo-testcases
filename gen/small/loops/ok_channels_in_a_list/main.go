// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

type conn struct{ quit chan int }

func (c *conn) stop() { close(c.quit) }

func main() {
	ctx, end := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer end()
	var wg sync.WaitGroup
	_ = &wg
	var qs []chan int
	for range 3 {
		q := make(chan int)
		qs = append(qs, q)
		wg.Go(func() { <-q })
	}
	<-ctx.Done()
	for _, q := range qs {
		close(q)
	}
	wg.Wait()
}
