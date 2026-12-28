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
	type cfg struct{ onStop func() }
	opt := func(f func()) func(*cfg) { return func(c *cfg) { c.onStop = f } }
	mk := func(os ...func(*cfg)) *cfg {
		c := &cfg{onStop: func() {}}
		for _, o := range os {
			o(c)
		}
		return c
	}
	c := mk(opt(func() { <-ctx.Done() }))
	<-ctx.Done()
	c.onStop()
}
