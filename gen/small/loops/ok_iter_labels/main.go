// want: exits

package main

import (
	"context"
	"os/signal"
	"slices"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := []int{1, 2}
	<-ctx.Done()
	func() {
		for range slices.Values(s) {
			select {
			case <-ctx.Done():
				return
			default:
			}
		}
		select {}
	}()
}
