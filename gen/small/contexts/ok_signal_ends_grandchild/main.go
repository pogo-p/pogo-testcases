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
	a, c1 := context.WithCancel(ctx)
	defer c1()
	b, c2 := context.WithTimeout(a, time.Hour)
	defer c2()
	<-b.Done()
}
