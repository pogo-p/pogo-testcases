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
	work(c)
	<-ctx.Done()
}
func work(c chan int) {
	for i := range three {
		if i == 2 {
			return
		}
		c <- 1
	}
}
func three(yield func(int) bool) {
	for i := range 3 {
		if !yield(i) {
			return
		}
	}
}
