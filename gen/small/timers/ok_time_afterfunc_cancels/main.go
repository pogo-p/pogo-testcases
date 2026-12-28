// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	cctx, cancel := context.WithCancel(context.WithoutCancel(ctx))
	time.AfterFunc(time.Second, cancel)
	<-cctx.Done()
}
