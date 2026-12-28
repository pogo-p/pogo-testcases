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
	c, done := make(chan int), make(chan int, 2)
	for range 2 {
		go func() {
			for range c {
			}
			done <- 1
		}()
	}
	c <- 1
	c <- 2
	close(c)
	<-done
	<-done
	<-ctx.Done()
}
