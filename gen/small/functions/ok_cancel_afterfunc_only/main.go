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
	a, x := context.WithCancel(context.Background())
	d := make(chan int)
	context.AfterFunc(a, func() { close(d) })
	<-ctx.Done()
	x()
	<-d
}
