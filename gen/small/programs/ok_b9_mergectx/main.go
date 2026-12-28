// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	a, ca := context.WithCancel(context.Background())
	defer ca()
	defer context.AfterFunc(ctx, ca)()
	<-a.Done()
}
