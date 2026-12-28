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
	work(c)
	<-ctx.Done()
}
func work(c chan int) {
	for i := 0; i < 3; i++ {
		defer func() { c <- 1 }()
	}
}
