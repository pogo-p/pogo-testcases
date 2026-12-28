// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	load := sync.OnceValue(func() bool { return len(os.Args) > 0 })
	<-ctx.Done()
	load()
	if load() {
		select {}
	}
}
