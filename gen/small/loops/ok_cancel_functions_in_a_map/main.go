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
	m := map[string]func(){}
	add := func(k string) {
		c, cancel := context.WithCancel(context.Background())
		m[k] = cancel
		wg.Go(func() { <-c.Done() })
	}
	add("a")
	add("b")
	<-ctx.Done()
	for _, f := range m {
		f()
	}
	wg.Wait()
}
