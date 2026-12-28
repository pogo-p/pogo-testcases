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
	<-ctx.Done()
	<-start()
}

func start() <-chan int { c := make(chan int); go func() { c <- 1 }(); return c }
