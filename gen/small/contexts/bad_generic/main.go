// want: hangs

package main

import (
	"context"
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

type box[T any] struct {
	v    T
	last func()
}

func (b *box[T]) set(f func()) { b.last = f }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := &stream{cancel: none}
	k := &box[int]{last: none}
	c, cancel := context.WithCancel(context.Background())
	k.set(cancel)
	s.wg.Go(func() { <-c.Done() })
	k.set(none)
	<-ctx.Done()
	k.last()
	s.wg.Wait()
}
