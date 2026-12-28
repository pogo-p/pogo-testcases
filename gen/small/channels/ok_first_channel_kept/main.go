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
	var first chan int
	for i := 0; i < 2; i++ {
		c := make(chan int, 20)
		if first == nil {
			first = c
		}
		for range 7 {
			first <- 1
		}
	}
	<-ctx.Done()
}
