// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func within(ctx context.Context, d time.Duration) (context.Context, func()) {
	if d == 0 {
		return ctx, func() {}
	}
	return context.WithTimeout(ctx, d)
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	c, end := within(ctx, time.Duration(len(os.Args)))
	defer end()
	<-c.Done()
}
