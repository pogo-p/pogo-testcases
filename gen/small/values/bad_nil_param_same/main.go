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
	var c chan int
	if len(os.Args) > 5 {
		c = make(chan int, 1)
	}
	f := func(c chan int) { c <- 1 }
	<-ctx.Done()
	f(c)
}
