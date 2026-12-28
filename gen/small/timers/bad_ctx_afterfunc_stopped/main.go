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
	ch := make(chan int)
	stopf := context.AfterFunc(ctx, func() { close(ch) })
	stopf()
	<-ctx.Done()
	<-ch
}
