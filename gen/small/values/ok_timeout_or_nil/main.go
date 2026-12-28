// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	done := make(chan int)
	var t <-chan time.Time
	if len(os.Args) > 5 {
		t = time.After(time.Millisecond)
	}
	go func() { <-ctx.Done(); close(done) }()
	select {
	case <-done:
	case <-t:
	}
}
