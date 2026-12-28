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
	var c chan int
	d := make(chan int)
	for i := range 2 {
		if c != nil {
			<-c
		}
		if i == 0 {
			c = d
		}
	}
	<-ctx.Done()
}
