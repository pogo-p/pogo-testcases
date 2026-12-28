// want: hangs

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
	type box struct{ c chan int }
	bs := []*box{{make(chan int, 17)}, {make(chan int, 17)}}
	for i := range 40 {
		bs[i%2].c <- 1
	}
	<-ctx.Done()
}
