// want: hangs

package main

import (
	"context"
	"log"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := &srv{l: log.New(stuck{}, "", 0)}
	<-ctx.Done()
	s.stop()
}

type srv struct{ l *log.Logger }

func (s *srv) stop() { s.l.Print("x") }

type stuck struct{}

func (stuck) Write(p []byte) (int, error) { select {} }
