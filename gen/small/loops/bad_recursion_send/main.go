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
	ch := make(chan int, 1)
	<-ctx.Done()
	emit(ch, 2)
}
func emit(ch chan int, n int) {
	ch <- n
	if n > 0 {
		emit(ch, n-1)
	}
}
