// want: hangs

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
	c := make(chan int, 2)
	<-ctx.Done()
	func() {
		for i := range 4 {
			if i > 0 {
				defer func() { c <- 1 }()
			}
		}
	}()
}
