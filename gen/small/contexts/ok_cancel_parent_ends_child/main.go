// want: exits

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
	defer end()
	<-ctx.Done()
	cancel()
	<-d.Done()
}
