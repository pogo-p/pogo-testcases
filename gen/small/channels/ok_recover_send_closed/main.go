// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int)
	close(c)
	func() { defer func() { _ = recover() }(); c <- 1 }()
	<-ctx.Done()
}
