// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

var few = len(os.Args) < 5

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
func (s *stream) restart()       { s.mu.Lock(); defer s.mu.Unlock(); s.stop(); s.start() }
func (s *stream) end()           { s.mu.Lock(); defer s.mu.Unlock(); s.stop() }
func (s *stream) forget()        { s.cancel = none }
func after(f, g func())          { g(); f() }
func wipe(f *context.CancelFunc) { *f = none }

type saved struct{ last context.CancelFunc }
type keeper struct {
	saved
	wg sync.WaitGroup
}

func (k *keeper) clear() { k.saved = saved{} }

type twin struct {
	mu     sync.Mutex
	cancel context.CancelFunc
	wg     sync.WaitGroup
}

func none() {}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	s := &stream{cancel: none}
	k := &keeper{saved: saved{last: none}}
	_, _ = s, k
	own, cancel := context.WithCancel(context.Background())
	defer cancel()
	_ = own
	s.restart()
	d := make(chan int)
	go func() { defer close(d); <-ctx.Done(); s.restart() }()
	<-ctx.Done()
	s.end()
	<-d
	s.wg.Wait()
}
