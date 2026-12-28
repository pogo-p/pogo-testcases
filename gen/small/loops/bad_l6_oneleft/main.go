// want: hangs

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
	var cs []*conn
	for _, k := range os.Args {
		_ = k
		c := &conn{make(chan int)}
		cs = append(cs, c)
	}
	done := make(chan int)
	<-ctx.Done()
	for _, c := range cs {
		c.stop()
	}
	<-done
}

type conn struct{ quit chan int }

func (c *conn) stop() { close(c.quit) }
func init() {
}
