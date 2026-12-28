// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

type writer struct{ in chan int }

func (w *writer) run(ctx context.Context) {
	for {
		select {
		case <-ctx.Done():
			return
		case <-w.in:
		}
	}
}
func produce(ctx context.Context, w *writer) {
	for ctx.Err() == nil {
		//pogo:returns the buffer holds a whole page
		w.in <- 1
	}
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	w := &writer{in: make(chan int, 1000)}
	var wg sync.WaitGroup
	wg.Add(2)
	go func() { defer wg.Done(); w.run(ctx) }()
	go func() { defer wg.Done(); produce(ctx, w) }()
	wg.Wait()
}
