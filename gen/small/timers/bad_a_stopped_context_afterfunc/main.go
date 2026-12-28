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
	undo := context.AfterFunc(ctx, func() { close(ch) })
	undo()
	<-ctx.Done()
	<-ch
}
