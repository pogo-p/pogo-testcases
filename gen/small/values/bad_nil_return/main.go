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
	f := func() chan int {
		if len(os.Args) > 5 {
			return make(chan int, 1)
		}
		return nil
	}
	c := f()
	<-ctx.Done()
	c <- 1
}
