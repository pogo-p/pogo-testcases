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
	work(c)
	<-ctx.Done()
}
func work(c chan int) {
	defer func() { _ = recover() }()
	for i := 0; ; i++ {
		if i == 2 {
			panic("x")
		}
		c <- 1
	}
}
