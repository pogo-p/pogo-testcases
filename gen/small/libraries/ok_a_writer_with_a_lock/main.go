// want: exits

package main

import (
	"context"
	"log/slog"
	"os/signal"
	"sync"
	"syscall"
)

type stuck struct{}

func (stuck) Write(p []byte) (int, error) { select {} }

type locked struct{ mu sync.Mutex }

func (l *locked) Write(p []byte) (int, error) { l.mu.Lock(); defer l.mu.Unlock(); return len(p), nil }

type handler struct{ slog.Handler }

func (handler) Handle(context.Context, slog.Record) error { select {} }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	w := &locked{}
	l := slog.New(slog.NewJSONHandler(w, nil)).With("a", 1)
	go l.Info("y")
	<-ctx.Done()
	l.Info("x")
	w.mu.Lock()
	w.mu.Unlock()
}
