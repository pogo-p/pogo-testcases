// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := &sv{done: make(chan int)}
	go func() { <-ctx.Done(); s.finish(os.ErrClosed); s.finish(nil) }()
	<-s.done
}

type sv struct {
	mu   sync.Mutex
	err  error
	done chan int
}

func (s *sv) finish(err error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.err != nil {
		return
	}
	s.err = err
	close(s.done)
}
func init() {
}
