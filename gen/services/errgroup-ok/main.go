// want: exits

// errgroup-ok runs a worker that lives as long as its group.
//
// Correct: the signal watcher returns an error, which cancels the group's own ctx and so the worker.
package main

import (
	"context"
	"errors"
	"log"
	"os/signal"
	"syscall"

	"golang.org/x/sync/errgroup"
)

var errStopped = errors.New("signal")

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM, syscall.SIGINT)
	defer stop()
	g, gctx := errgroup.WithContext(context.Background())
	g.Go(func() error {
		<-ctx.Done()
		return errStopped
	})
	g.Go(func() error {
		<-gctx.Done()
		return nil
	})
	log.Print("stopped: ", g.Wait())
}
