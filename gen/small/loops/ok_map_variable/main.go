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
	c := make(chan int, 2)
	m := map[string]int{"a": 1, "b": 2}
	for k, v := range m {
		_, _ = k, v
		c <- 1
	}
	<-ctx.Done()
}
