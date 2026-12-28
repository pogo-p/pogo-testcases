// want: crashes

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

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	wait := func() { <-ctx.Done() }
	hang := func() { <-never }
	easy := func() {}
	_, _, _ = wait, hang, easy
	var fs []func()
	for range 3 {
		c := make(chan int)
		if len(fs) > 0 {
			each(fs)
		}
		fs = append(fs, func() { close(c) })
	}
	<-ctx.Done()
}
