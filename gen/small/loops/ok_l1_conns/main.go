// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	m := &mgr{by: map[string]*conn{}}
	m.add("a")
	m.add("b")
	<-ctx.Done()
	for _, c := range m.by {
		c.stop()
	}
	for _, c := range m.by {
		<-c.gone
	}
}

type conn struct{ quit, gone chan int }

func (c *conn) stop() { close(c.quit) }
func (c *conn) run()  { defer close(c.gone); <-c.quit }

type mgr struct{ by map[string]*conn }

func (m *mgr) add(k string) { c := &conn{make(chan int), make(chan int)}; m.by[k] = c; go c.run() }
func init() {
}
