// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var o sync.Once
	go o.Do(func() { select {} })
	time.Sleep(1)
	<-ctx.Done()
	o.Do(func() {})
}
