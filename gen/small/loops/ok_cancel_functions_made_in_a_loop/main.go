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
	var fs []func()
	for range 3 {
		c, cancel := context.WithCancel(context.Background())
		fs = append(fs, cancel)
		wg.Go(func() { <-c.Done() })
	}
	<-ctx.Done()
	for _, f := range fs {
		f()
	}
	wg.Wait()
}
