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

type saved struct{ last context.CancelFunc }
type keeper struct {
	saved
	wg sync.WaitGroup
}

func (k *keeper) start() {
	ctx, cancel := context.WithCancel(context.Background())
	k.last = cancel
	k.wg.Go(func() { <-ctx.Done() })
}
func (k *keeper) clear() { k.saved = saved{} }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := &stream{cancel: none}
	_ = s
	k := &keeper{last: none}
	k.start()
	k.clear()
	<-ctx.Done()
	if k.last != nil {
		k.last()
	}
	k.wg.Wait()
}
