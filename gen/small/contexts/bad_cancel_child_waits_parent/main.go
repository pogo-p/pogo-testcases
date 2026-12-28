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
	d, end := context.WithCancel(c)
	defer cancel()
	<-ctx.Done()
	end()
	<-d.Done()
	<-c.Done()
}
