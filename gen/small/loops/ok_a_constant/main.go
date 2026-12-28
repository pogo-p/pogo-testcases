// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	res := make(chan int)
	for range 10 {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	for range 10 {
		<-res
	}
}
