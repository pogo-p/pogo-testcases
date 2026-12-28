// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int)
	d := make(chan string)
	close(d)
	<-ctx.Done()
	recv(d)
	recv(c)
}
func recv[T any](c chan T) { <-c }
