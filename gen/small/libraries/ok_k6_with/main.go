// want: exits

package main

import (
	"context"
	"log"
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
	l := slog.New(slog.NewJSONHandler(h, &slog.HandlerOptions{ReplaceAttr: func(_ []string, a slog.Attr) slog.Attr { return a }})).With("a", 1)
	slog.SetDefault(l)
	go func() { <-ctx.Done(); slog.Info("x"); log.Print("y") }()
	<-ctx.Done()
	l.WithGroup("g").Info("bye")
}

type hw struct{ mu sync.Mutex }

func (w *hw) Write(p []byte) (int, error) { w.mu.Lock(); defer w.mu.Unlock(); return len(p), nil }
