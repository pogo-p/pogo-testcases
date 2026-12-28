// want: hangs

package main

import (
	"context"
	"fmt"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	ch := make(chan int)
	var good, bad fmt.Stringer
	_, _ = good, bad
	fs := []func(int){func(n int) { ch <- n }, func(int) {}, func(n int) { ch <- n }}
	go func() {
		for i, f := range fs {
			f(i)
		}
	}()
	<-ch
	<-ch
	<-ctx.Done()
	<-ch
}
