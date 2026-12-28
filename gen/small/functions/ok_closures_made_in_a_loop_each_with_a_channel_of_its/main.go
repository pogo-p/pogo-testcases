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
	var fs []func()
	for range 3 {
		c := make(chan int, 1)
		c <- 1
		fs = append(fs, func() { <-c })
	}
	<-ctx.Done()
	for _, f := range fs {
		f()
	}
}
