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
	for range (list{1, 2}).all {
		c <- 1
	}
	<-ctx.Done()
}

type list []int

func (l list) all(yield func(int) bool) {
	for _, x := range l {
		if !yield(x) {
			return
		}
	}
}
