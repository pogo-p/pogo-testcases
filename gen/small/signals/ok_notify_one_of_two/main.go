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
	m := []chan os.Signal{make(chan os.Signal, 1), make(chan os.Signal, 1)}
	stop()
	signal.Notify(m[len(os.Args)%2], syscall.SIGINT, syscall.SIGTERM)
	select {
	case <-m[0]:
	case <-m[1]:
	}
}
