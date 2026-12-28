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
	a, b := make(chan int), make(chan int)
	left := func() bool { return a != nil || b != nil }
	go func() { <-ctx.Done(); close(a) }()
	go func() { <-ctx.Done(); close(b) }()
	for left() {
		select {
		case <-a:
			a = nil
		case <-b:
			b = nil
		}
	}
}
