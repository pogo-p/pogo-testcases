// want: hangs

package main

import (
	"context"
	"log/slog"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	l := slog.New(han{slog.NewTextHandler(os.Stderr, nil)})
	<-ctx.Done()
	l.With("a", 1).Info("bye")
}

type han struct{ slog.Handler }

func (h han) Handle(ctx context.Context, r slog.Record) error { select {} }
func (h han) WithAttrs(as []slog.Attr) slog.Handler           { return han{h.Handler.WithAttrs(as)} }
