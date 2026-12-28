// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	ch := make(chan int)
	<-ctx.Done()
	defer func() { _ = recover() }()
	func() {
		defer func() {
			if len(os.Args) > 1 {
				_ = recover()
			}
		}()
		close(ch)
		close(ch)
	}()
}
