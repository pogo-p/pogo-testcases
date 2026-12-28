// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

var few = len(os.Args) < 5

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	a := make(chan int)
	in := a
	dead := func() bool { return in == nil }
	go func() { <-ctx.Done(); close(a) }()
	for !dead() {
		select {
		case _, ok := <-in:
			if !ok {
				in = nil
			}
		}
	}
}
