// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 1)
	for i, x := range pairs {
		_, _ = i, x
		c <- 1
	}
	<-ctx.Done()
}
func pairs(yield func(int, string) bool) { _ = yield(0, "a") && yield(1, "b") }
