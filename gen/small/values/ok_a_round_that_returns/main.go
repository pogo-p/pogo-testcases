// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

var wg sync.WaitGroup
var up, never = make(chan int), make(chan int)

func all(ts ...func()) {
	for _, f := range ts {
		wg.Go(f)
	}
}
func each(ts []func()) {
	for _, f := range ts {
		f()
	}
}

func first(ts []func() error) error {
	for _, f := range ts {
		if err := f(); err != nil {
			return err
		}
	}
	return nil
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	wait := func() { <-ctx.Done() }
	hang := func() { <-never }
	easy := func() {}
	_, _, _ = wait, hang, easy
	err := first([]func() error{func() error { return context.Canceled }, func() error { <-never; return nil }})
	<-ctx.Done()
	_ = err
}
