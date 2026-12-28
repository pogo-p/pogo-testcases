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
	c := make(chan int, 1)
	<-ctx.Done()
	func() {
		for range 2 {
			defer func() { <-c }()
			defer func() { c <- 1 }()
		}
	}()
}
