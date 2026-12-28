// want: hangs

package main

import (
	"context"
	"errors"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	errc := make(chan error)
	var wg sync.WaitGroup
	wg.Go(func() { errc <- errors.New("bind") })
	wg.Go(func() { <-ctx.Done(); errc <- nil })
	select {
	case <-ctx.Done():
	case <-errc:
	}
	wg.Wait()
}
