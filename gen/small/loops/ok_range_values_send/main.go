// want: exits

package main

import (
	"context"
	"os/signal"
	"slices"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := []int{1, 2}
	c := make(chan int)
	go func() {
		for x := range slices.Values(s) {
			select {
			case c <- x:
			case <-ctx.Done():
				return
			}
		}
	}()
	<-ctx.Done()
}
