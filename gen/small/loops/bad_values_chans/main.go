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
	a, b := make(chan int), make(chan int)
	s := []chan int{a, b}
	close(a)
	<-ctx.Done()
	for c := range slices.Values(s) {
		<-c
	}
}
