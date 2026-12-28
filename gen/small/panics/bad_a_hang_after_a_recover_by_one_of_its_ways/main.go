// want: crashes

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
	<-ctx.Done()
	func() {
		defer func() {
			if len(os.Args) > 1 {
				_ = recover()
			}
		}()
		panic("x")
	}()
	select {}
}
