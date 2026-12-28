// want: hangs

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
	s := &sv{}
	c, cancel := context.WithCancel(context.Background())
	if len(os.Args) > 5 {
		s.cancel = cancel
	}
	<-ctx.Done()
	if s.cancel != nil {
		s.cancel()
	}
	<-c.Done()
}

type sv struct{ cancel func() }

func init() {
}
