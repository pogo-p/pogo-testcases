// want: exits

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
	m := map[string]*conn{os.Args[0]: {make(chan int)}}
	<-ctx.Done()
	for _, c := range m {
		c.stop()
	}
}

type conn struct{ quit chan int }

func (c *conn) stop() { close(c.quit) }
func init() {
}
