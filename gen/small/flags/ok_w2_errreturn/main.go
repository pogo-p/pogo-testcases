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
	s := &sv{}
	if err := s.open(); err != nil {
		return
	}
	<-ctx.Done()
	if s.c != nil {
		<-s.c
	}
}

type sv struct{ c chan int }

func (s *sv) open() error {
	if len(os.Args) > 5 {
		return os.ErrClosed
	}
	s.c = make(chan int)
	go func() { s.c <- 1 }()
	return nil
}
func init() {
}
