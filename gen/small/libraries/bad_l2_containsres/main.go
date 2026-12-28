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
	c := make(chan int)
	ok := slices.ContainsFunc([]int{1}, func(int) bool { return true })
	<-ctx.Done()
	if ok {
		<-c
	}
}
