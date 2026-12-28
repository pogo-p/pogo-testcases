// want: exits

package main

import (
	"context"
	"errors"
	"os"
	"os/signal"
	"syscall"
)

var few = len(os.Args) < 5

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	ns := os.Args
	c := make(chan error, len(ns))
	for range ns {
		go func() { c <- nil }()
	}
	var all error
	for range ns {
		if err := <-c; err != nil {
			all = errors.Join(all, err)
		}
	}
	_ = all
	<-ctx.Done()
}
