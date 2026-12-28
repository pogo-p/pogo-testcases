// want: hangs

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
	c := make(chan int, 2)
	<-ctx.Done()
	func() {
		for range 3 {
			defer func() { _ = recover(); c <- 1 }()
		}
		panic("x")
	}()
}
