// want: hangs

package main

import (
	"context"
	"os/signal"
	"runtime"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	go func() { select {} }()
	<-ctx.Done()
	runtime.Goexit()
}
