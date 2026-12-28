// want: hangs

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
	f := func() int {
		for x := range slices.Values(s) {
			if x == 2 {
				return x
			}
		}
		return 0
	}
	<-ctx.Done()
	if f() > 0 {
		<-c
	}
}
