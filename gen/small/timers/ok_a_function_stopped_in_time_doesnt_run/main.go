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
	n := make(chan int, 1)
	stop2 := context.AfterFunc(ctx, func() { n <- 1 })
	if stop2() {
		n <- 1
	}
	<-ctx.Done()
}
