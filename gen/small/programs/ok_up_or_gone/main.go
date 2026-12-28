// want: exits

package main

import (
	"context"
	"net"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

type server struct{ up chan struct{} }

func (s *server) Run(ctx context.Context) error {
	l, err := net.Listen("unix", "/tmp/x.sock")
	if err != nil {
		return err
	}
	defer l.Close()
	select {
	case s.up <- struct{}{}:
	case <-ctx.Done():
		return nil
	}
	go s.beat(ctx)
	<-ctx.Done()
	return nil
}

func (s *server) beat(ctx context.Context) {
	t := time.NewTicker(time.Second)
	defer t.Stop()
	for {
		select {
		case <-t.C:
		case <-ctx.Done():
			return
		}
	}
}

type rotator struct{ mu sync.Mutex }

func (r *rotator) Run(ctx context.Context) error {
	for {
		select {
		case <-time.After(time.Second):
			r.mu.Lock()
			r.mu.Unlock()
		case <-ctx.Done():
			return nil
		}
	}
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	ctx, cancel := context.WithCancel(ctx)
	defer cancel()
	s, r := &server{up: make(chan struct{})}, &rotator{}
	var wg sync.WaitGroup
	wg.Go(func() {
		if s.Run(ctx) != nil {
			cancel()
		}
	})
	wg.Go(func() { r.Run(ctx) })
	select {
	case <-s.up:
	case <-ctx.Done():
	}
	r.mu.Lock()
	r.mu.Unlock()
	wg.Wait()
}
