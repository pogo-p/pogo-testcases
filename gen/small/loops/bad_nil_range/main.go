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
		c = make(chan int)
		close(c)
	}
	<-ctx.Done()
	for range c {
	}
}
