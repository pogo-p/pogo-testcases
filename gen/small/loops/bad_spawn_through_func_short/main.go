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
	ch := make(chan int)
	start := func(n int) { go func() { ch <- n }() }
	<-ctx.Done()
	for i := range 2 {
		start(i)
	}
	for range 3 {
		<-ch
	}
}
