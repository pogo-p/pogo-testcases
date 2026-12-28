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
	c := make(chan int)
	time.AfterFunc(time.Millisecond, func() { close(c) })
	<-c
	<-ctx.Done()
}
