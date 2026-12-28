// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := &sv{}
	s.start(ctx)
	<-ctx.Done()
	s.stop()
	s.stop()
}

type sv struct {
	mu     sync.Mutex
	wg     sync.WaitGroup
	cancel context.CancelFunc
}

func (s *sv) start(ctx context.Context) {
	c, cancel := context.WithCancel(context.WithoutCancel(ctx))
	s.cancel = cancel
	s.wg.Go(func() { <-c.Done() })
}
func (s *sv) stop() {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.cancel != nil {
		s.cancel()
		s.cancel = nil
	}
	s.wg.Wait()
}
func init() {
}
