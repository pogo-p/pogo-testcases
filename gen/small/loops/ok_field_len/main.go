// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type srv struct{ names []string }
	s := &srv{names: os.Args}
	res := make(chan int)
	for range s.names {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	for range s.names {
		<-res
	}
}
