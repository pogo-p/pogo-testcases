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
	t := time.NewTimer(time.Hour)
	f := t.Reset
	<-ctx.Done()
	f(time.Millisecond)
	<-ch
}
