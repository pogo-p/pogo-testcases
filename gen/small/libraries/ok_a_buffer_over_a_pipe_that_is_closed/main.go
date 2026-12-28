// want: exits

package main

import (
	"bufio"
	"context"
	"io"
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
	r, w := io.Pipe()
	b := bufio.NewReader(r)
	go func() { <-ctx.Done(); _ = w.Close() }()
	_, _ = b.ReadString('\n')
}
