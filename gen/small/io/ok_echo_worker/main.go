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
	items := os.Args
	in, out := make(chan string), make(chan string, 4)
	go func() {
		for j := range in {
			out <- j
		}
	}()
	<-ctx.Done()
	for _, x := range items {
		in <- x
	}
	for range items {
		<-out
	}
	close(in)
}
