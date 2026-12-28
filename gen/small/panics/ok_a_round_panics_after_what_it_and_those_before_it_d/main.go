// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int, 3)
	<-ctx.Done()
	func() {
		defer func() { recover() }()
		for range 3 {
			d := make(chan int, 1)
			defer func() { d <- 1; <-d; c <- 1 }()
			if len(c) > 9 || len(os.Args) > 1 {
				panic(1)
			}
		}
	}()
}
