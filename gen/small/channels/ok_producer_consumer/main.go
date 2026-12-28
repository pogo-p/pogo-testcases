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
	out := make(chan string)
	<-ctx.Done()
	go func() {
		for _, x := range items {
			out <- x
		}
	}()
	for range items {
		<-out
	}
}
