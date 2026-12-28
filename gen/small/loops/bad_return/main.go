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
	c := make(chan int, 2)
	work(c)
	<-ctx.Done()
}
func work(c chan int) {
	i := 0
	for {
		if i == 3 {
			return
		}
		i++
		c <- 1
	}
}
