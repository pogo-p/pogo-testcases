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
	c := make(chan int, 1)
	<-ctx.Done()
	func() {
		for i := range 4 {
			defer func() { c <- 1 }()
			if i == 1 {
				return
			}
		}
	}()
}
