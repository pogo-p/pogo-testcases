// want: exits

package main

import (
	"context"
	"errors"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := &sv{}
	<-ctx.Done()
	s.run()
	if s.err == nil {
		select {}
	}
}

type sv struct{ err error }

func (s *sv) run() { s.err = nil; s.err = errors.New("x") }
func init() {
}
