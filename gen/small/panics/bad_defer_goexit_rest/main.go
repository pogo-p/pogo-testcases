// want: hangs

package main

import (
	"context"
	"os/signal"
	"runtime"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int, 2)
	d := make(chan int)
	go func() {
		defer close(d)
		for range 3 {
			defer func() { c <- 1 }()
		}
		<-ctx.Done()
		runtime.Goexit()
	}()
	<-d
}
