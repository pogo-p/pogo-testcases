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
	n := len(os.Args)
	show := func() int { return n }
	_ = show()
	res := make(chan int)
	for range n {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	for range n {
		<-res
	}
}
