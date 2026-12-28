// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()

	f := sync.OnceValue(func() int { return 1 })
	_ = f()
	<-ctx.Done()
	_ = f()
}
