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
	a := make(chan int)
	in := a
	go func() { <-ctx.Done(); close(a) }()
	for in != nil {
		select {
		case _, ok := <-in:
			if !ok {
				in = nil
			}
		}
	}
}
