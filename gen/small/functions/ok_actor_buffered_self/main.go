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
	q := make(chan func(), 1)
	d := make(chan int)
	go func() {
		defer close(d)
		for f := range q {
			f()
			return
		}
	}()
	<-ctx.Done()
	q <- func() { q <- func() {} }
	<-d
}
