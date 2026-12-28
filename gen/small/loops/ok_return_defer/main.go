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
	c := make(chan int, 1)
	work(c)
	<-ctx.Done()
}
func work(c chan int) {
	for {
		defer func() { c <- 1 }()
		return
	}
}
