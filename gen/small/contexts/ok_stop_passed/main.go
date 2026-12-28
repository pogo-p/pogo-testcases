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
	t := time.AfterFunc(time.Hour, func() {})
	do := func(f func() bool) { f() }
	<-ctx.Done()
	do(t.Stop)
}
