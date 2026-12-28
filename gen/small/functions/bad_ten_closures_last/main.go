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
	c := make(chan int)
	mk := func(i int) func() {
		return func() {
			if i == 9 {
				<-c
			}
		}
	}
	var fs []func()
	for i := range 10 {
		fs = append(fs, mk(i))
	}
	<-ctx.Done()
	for _, f := range fs {
		f()
	}
}
