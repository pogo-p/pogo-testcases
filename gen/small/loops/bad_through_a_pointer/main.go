// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	type cfg struct {
		Workers int
		names   []string
	}
	c := &cfg{Workers: len(os.Args) + 1, names: os.Args}
	more := func(p *int) { *p++ }
	res := make(chan int)
	for range c.Workers {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	more(&c.Workers)
	for range c.Workers {
		<-res
	}
}
