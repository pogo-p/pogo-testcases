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
	q := os.Args
	<-ctx.Done()
	for len(q) > 0 {
		q = q[1:]
		time.Sleep(time.Millisecond)
	}
}
