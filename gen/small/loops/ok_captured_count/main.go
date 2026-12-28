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
	n := len(os.Args) + 1
	res := make(chan int)
	show := func() int { return n }
	_ = show()
	for range n {
		go func() { <-ctx.Done(); res <- show() }()
	}
	for range n {
		<-res
	}
}
