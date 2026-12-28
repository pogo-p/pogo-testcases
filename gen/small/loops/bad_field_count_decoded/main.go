// want: hangs

package main

import (
	"context"
	"encoding/json"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type cfg struct{ Workers int }
	c := &cfg{Workers: len(os.Args) + 1}
	res := make(chan int)
	load := func(c *cfg) { _ = json.Unmarshal([]byte("{\"Workers\":9}"), c) }
	for range c.Workers {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	load(c)
	for range c.Workers {
		<-res
	}
}
