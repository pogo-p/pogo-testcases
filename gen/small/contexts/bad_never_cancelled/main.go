// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c, cancel := context.WithCancel(context.Background())
	defer cancel()
	<-ctx.Done()
	<-c.Done()
}
