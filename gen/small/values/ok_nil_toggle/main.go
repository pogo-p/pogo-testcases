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
	src := make(chan int)
	var out chan int
	snk := make(chan int)
	go func() {
		for {
			select {
			case src <- 1:
			case <-snk:
			case <-ctx.Done():
				return
			}
		}
	}()
	in := src
	for {
		select {
		case <-in:
			in, out = nil, snk
		case out <- 1:
			in, out = src, nil
		case <-ctx.Done():
			return
		}
	}
}
