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
	cs := map[int]chan int{1: make(chan int)}
	close(cs[1])
	<-ctx.Done()
	delete(cs, 1)
	<-cs[1]
}
