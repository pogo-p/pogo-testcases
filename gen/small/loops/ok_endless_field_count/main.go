// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type q struct{ n int }
	x := &q{n: 3}
	less := func() { x.n-- }
	<-ctx.Done()
	for x.n > 0 {
		less()
		time.Sleep(time.Millisecond)
	}
}
