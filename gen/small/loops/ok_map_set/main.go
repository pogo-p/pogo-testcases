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
	m := map[string]int{}
	m["a"], m["b"] = 1, 2
	for range m {
		c <- 1
	}
	<-ctx.Done()
}
