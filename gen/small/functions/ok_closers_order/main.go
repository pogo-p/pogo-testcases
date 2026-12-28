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
	var cl []func()
	a := make(chan int)
	cl = append(cl, func() { close(a) })
	cl = append(cl, func() { <-a })
	<-ctx.Done()
	for _, c := range cl {
		c()
	}
}
