// want: crashes

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := &conn{make(chan int)}
	cs := []*conn{}
	for _, a := range append(os.Args, "x") {
		_ = a
		cs = append(cs, c)
	}
	cs = append(cs, c)
	<-ctx.Done()
	for _, c := range cs {
		c.stop()
	}
}

type conn struct{ quit chan int }

func (c *conn) stop() { close(c.quit) }
func init() {
}
