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
	for range 3 {
		s.reload()
	}
	<-ctx.Done()
	s.reload()
	s.cancel()
	s.wg.Wait()
}

type sv struct {
	cancel context.CancelFunc
	wg     sync.WaitGroup
}

func (s *sv) reload() {
	if s.cancel != nil {
		s.cancel()
		s.wg.Wait()
	}
	c, cancel := context.WithCancel(context.Background())
	s.cancel = cancel
	s.wg.Go(func() { <-c.Done() })
}
func init() {
}
