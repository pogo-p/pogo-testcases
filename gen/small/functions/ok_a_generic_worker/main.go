// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

type box[T any] struct{ in chan T }

func (b *box[T]) run(ctx context.Context) {
	for {
		select {
		case <-ctx.Done():
			return
		case <-b.in:
		}
	}
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	b := &box[int]{in: make(chan int)}
	b.run(ctx)
}
