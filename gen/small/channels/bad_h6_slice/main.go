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
	cs := []chan int{make(chan int)}
	close(cs[0])
	<-ctx.Done()
	cs[0] = nil
	<-cs[0]
}
