// want: exits

package main

import (
	"context"
	"net"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var wg sync.WaitGroup
	wg.Go(func() {
		back := time.Second
		for {
			if err := dial(ctx); err != nil && ctx.Err() != nil {
				return
			}
			select {
			case <-time.After(back):
				back *= 2
			case <-ctx.Done():
				return
			}
		}
	})
	wg.Wait()
}
func dial(ctx context.Context) error {
	d := net.Dialer{}
	c, err := d.DialContext(ctx, "tcp", "127.0.0.1:1")
	if err != nil {
		return err
	}
	defer c.Close()
	return nil
}
func init() {
}
