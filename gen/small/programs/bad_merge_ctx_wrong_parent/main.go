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
	c, cancel := context.WithCancel(context.Background())
	defer cancel()
	s := context.AfterFunc(c, stop)
	defer s()
	<-ctx.Done()
	<-c.Done()
}
