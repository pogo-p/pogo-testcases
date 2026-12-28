// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	_ = ctx
	prev := make(chan int)
	close(prev)
	for range 4 {
		d := make(chan int)
		p := prev
		go func() { defer close(d); <-ctx.Done(); <-p }()
		prev = d
	}
	<-prev
}
