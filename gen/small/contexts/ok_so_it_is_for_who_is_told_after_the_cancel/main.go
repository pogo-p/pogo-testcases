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
	t := make(chan int)
	go func() {
		<-t
		if child.Err() == nil {
			select {}
		}
		close(done)
	}()
	<-ctx.Done()
	cancel()
	close(t)
	<-done
}
