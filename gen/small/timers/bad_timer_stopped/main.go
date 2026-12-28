// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	ch := make(chan int)
	t := time.AfterFunc(time.Hour, func() { close(ch) })
	<-ctx.Done()
	t.Stop()
	<-ch
}
