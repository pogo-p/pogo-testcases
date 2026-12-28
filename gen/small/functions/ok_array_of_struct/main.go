// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type s struct{ c chan int }
	xs := [2]s{{make(chan int, 1)}, {make(chan int, 1)}}
	xs[0].c <- 1
	xs[1].c <- 1
	<-ctx.Done()
	for _, x := range xs {
		<-x.c
	}
}
