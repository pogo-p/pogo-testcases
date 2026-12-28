// want: exits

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
	if c, ok := cs[1]; ok {
		<-c
	}
}
