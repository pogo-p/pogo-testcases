// want: exits

package main

import (
	"context"
	"fmt"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	type cfg struct{ Workers int }
	read := func() (c cfg) {
		if len(os.Args) > 0 {
			fmt.Sscan("9", &c)
			c.Workers = 3
		}
		return c
	}
	c := read()
	res := make(chan int)
	for range c.Workers {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	for range c.Workers {
		<-res
	}
}
