// want: hangs

package main

import (
	"context"
	"log/slog"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int)
	go func() {
		for {
			select {
			case <-c:
			case <-ctx.Done():
				return
			}
		}
	}()
	slog.SetDefault(slog.New(slog.NewTextHandler(chw{c}, nil)))
	<-ctx.Done()
	time.Sleep(50 * time.Millisecond)
	slog.Info("bye")
}

type chw struct{ c chan int }

func (w chw) Write(p []byte) (int, error) { w.c <- 1; return len(p), nil }
