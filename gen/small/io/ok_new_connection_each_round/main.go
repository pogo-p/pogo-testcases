// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

type conn struct{ lost chan int }

func dial(ctx context.Context) *conn {
	c := &conn{lost: make(chan int)}
	go func() { <-ctx.Done(); close(c.lost) }()
	return c
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	for ctx.Err() == nil {
		c := dial(ctx)
		<-c.lost
	}
}
