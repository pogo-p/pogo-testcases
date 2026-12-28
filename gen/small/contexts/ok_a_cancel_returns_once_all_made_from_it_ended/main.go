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
	<-ctx.Done()
	cancel()
	if child.Err() == nil {
		<-done
	}
}
