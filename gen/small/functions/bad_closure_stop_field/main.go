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
	type s struct{ quit chan int }
	x := s{quit: make(chan int)}
	go func() { <-ctx.Done(); y := s{quit: make(chan int)}; close(y.quit) }()
	<-x.quit
}
