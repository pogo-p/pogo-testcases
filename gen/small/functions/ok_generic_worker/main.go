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
	drain := func(c <-chan int) {
		for range c {
		}
	}
	ch := make(chan int)
	go func() { defer close(ch); <-ctx.Done() }()
	drain(ch)
}
