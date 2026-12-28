// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"slices"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	b := []byte(os.Args[0])
	<-ctx.Done()
	for !slices.Equal(b, nil) {
		time.Sleep(time.Millisecond)
	}
}
