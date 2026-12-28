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
	res := make(chan int)
	for i := 1; i <= 10; i++ {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	for range 10 {
		<-res
	}
}
