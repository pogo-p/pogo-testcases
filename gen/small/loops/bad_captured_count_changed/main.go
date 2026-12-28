// want: hangs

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
	show := func() { n++ }
	for range n {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	show()
	for range n {
		<-res
	}
}
