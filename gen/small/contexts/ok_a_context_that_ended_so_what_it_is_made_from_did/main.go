// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	_ = ctx
	parent, cancel := context.WithCancel(context.Background())
	child, cc := context.WithCancel(parent)
	defer cc()
	done := make(chan int)
	g, gc := context.WithCancel(child)
	defer gc()
	<-ctx.Done()
	go cancel()
	<-g.Done()
	if child.Err() == nil {
		<-done
	}
}
