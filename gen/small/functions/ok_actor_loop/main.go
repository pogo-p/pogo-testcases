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
	q := make(chan func())
	d := make(chan int)
	go func() {
		defer close(d)
		for f := range q {
			f()
		}
	}()
	n := 0
	q <- func() { n++ }
	<-ctx.Done()
	q <- func() { n-- }
	close(q)
	<-d
}
