// want: hangs

package main

import (
	"context"
	"os/signal"
	"strings"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 2)
	for range strings.Split("a,b,c", ",") {
		c <- 1
	}
	<-ctx.Done()
}
