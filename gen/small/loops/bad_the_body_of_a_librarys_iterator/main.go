// want: hangs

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
	never := make(chan int)
	<-ctx.Done()
	for range slices.Backward([]int{1, 2}) {
		<-never
	}
}
