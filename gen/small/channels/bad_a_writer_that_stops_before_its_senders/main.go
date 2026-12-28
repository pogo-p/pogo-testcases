// want: hangs, rarely

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

type W struct{ in chan int }

func (w *W) start(ctx context.Context) func() {
	ctx, cancel := context.WithCancel(ctx)
	done := make(chan int)
	go func() {
		defer close(done)
		for {
			select {
			case <-ctx.Done():
				return
			case <-w.in:
			}
		}
	}()
	return func() { cancel(); <-done }
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	w := &W{in: make(chan int)}
	defer w.start(ctx)()
	for ctx.Err() == nil {
		w.in <- 1
	}
}
