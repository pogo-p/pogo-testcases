// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"slices"
	"syscall"
)

var few = len(os.Args) < 5

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int, 1)
	c <- 1
	<-ctx.Done()
	for range slices.Values([]int{1, 2}) {
		<-c
		break
	}
}
