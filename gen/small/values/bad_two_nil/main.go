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
	var a, b chan int
	if len(os.Args) > 5 {
		a = make(chan int, 1)
		b = make(chan int, 1)
		a <- 1
	}
	<-ctx.Done()
	select {
	case <-a:
	case b <- 1:
	}
}
