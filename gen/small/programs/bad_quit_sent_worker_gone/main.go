// want: hangs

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
	quit := make(chan int)
	go func() {
		if _, err := os.ReadFile("/nonexistent"); err != nil {
			return
		}
		<-quit
	}()
	<-ctx.Done()
	quit <- 1
}
