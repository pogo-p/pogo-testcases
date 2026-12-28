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
	c := make(chan int, 3)
	i := 0
	p := &i
	for *p < 3 {
		*p++
		c <- 1
	}
	<-ctx.Done()
}
