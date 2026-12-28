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
	c := make(chan int, 2)
	<-ctx.Done()
	c <- 1
	c <- 2
}
