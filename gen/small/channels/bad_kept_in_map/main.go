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
	m := map[int]chan int{0: make(chan int, 17)}
	for range 18 {
		m[0] <- 1
	}
	<-ctx.Done()
}
