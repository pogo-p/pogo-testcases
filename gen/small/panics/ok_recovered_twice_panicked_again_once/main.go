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
	ch := make(chan int)
	<-ctx.Done()
	defer func() { _ = recover() }()
	defer func() {
		if r := recover(); r != nil {
			panic(r)
		}
	}()
	close(ch)
	close(ch)
}
