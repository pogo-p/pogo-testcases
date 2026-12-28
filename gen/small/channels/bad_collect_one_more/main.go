// want: hangs

package main

import (
	"context"
	"errors"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	fs := make([]int, len(os.Args)+1)
	c := make(chan error)
	for range fs {
		go func() { c <- nil }()
	}
	var all error
	for range fs {
		if err := <-c; err != nil {
			all = errors.Join(all, err)
		}
	}
	_ = all
	<-ctx.Done()
	<-c
}
