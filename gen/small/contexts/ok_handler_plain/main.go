// want: exits

package main

import (
	"context"
	"net/http"
	"os/signal"
	"sync"
	"syscall"
)

type stream struct {
	mu     sync.Mutex
	cancel context.CancelFunc
	wg     sync.WaitGroup
}

func (s *stream) stop() { s.cancel(); s.wg.Wait() }
func (s *stream) start() {
	ctx, cancel := context.WithCancel(context.Background())
	s.cancel = cancel
	s.wg.Go(func() { <-ctx.Done() })
}
func (s *stream) restart() { s.mu.Lock(); defer s.mu.Unlock(); s.stop(); s.start() }
func (s *stream) end()     { s.mu.Lock(); defer s.mu.Unlock(); s.stop() }
func none()                {}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := &stream{cancel: none}
	_ = s
	srv := &http.Server{}
	c, cancel := context.WithCancel(context.Background())
	s.wg.Go(func() { <-c.Done() })
	srv.RegisterOnShutdown(cancel)
	<-ctx.Done()
	srv.Shutdown(context.Background())
	s.wg.Wait()
}
