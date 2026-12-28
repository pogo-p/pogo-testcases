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
	var cs []closer
	for range 2 {
		c := &conn{done: make(chan int)}
		go c.loop()
		cs = append(cs, c)
	}
	<-ctx.Done()
	for _, c := range cs {
		c.Close()
	}
}

type closer interface{ Close() }
type conn struct {
	once sync.Once
	done chan int
	wg   sync.WaitGroup
}

func (c *conn) loop()  { <-c.done }
func (c *conn) Close() { c.once.Do(func() { close(c.done) }) }
func init() {
}
