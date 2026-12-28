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
	cs := map[string]chan int{"a": make(chan int)}
	<-ctx.Done()
	<-cs["a"]
}
