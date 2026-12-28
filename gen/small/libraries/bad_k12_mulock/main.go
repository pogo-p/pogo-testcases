// want: hangs

package main

import (
	"context"
	"log/slog"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	h := &hw{}
	l := slog.New(slog.NewTextHandler(h, nil))
	<-ctx.Done()
	h.mu.Lock()
	l.Info("bye")
	h.mu.Unlock()
}

type hw struct{ mu sync.Mutex }

func (w *hw) Write(p []byte) (int, error) { w.mu.Lock(); defer w.mu.Unlock(); return len(p), nil }
