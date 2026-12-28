// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c, cancel := context.WithTimeout(context.Background(), time.Millisecond)
	defer cancel()
	<-c.Done()
	<-ctx.Done()
}
