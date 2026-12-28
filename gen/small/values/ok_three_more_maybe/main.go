// want: exits

package main

import (
	"context"
	"os"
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
	ts := []func(){func() { up <- 1 }, wait}
	if len(os.Args) > 3 {
		ts = append(ts, easy)
	}
	if len(os.Args) > 4 {
		ts = append(ts, easy)
	}
	if len(os.Args) > 5 {
		ts = append(ts, wait)
	}
	all(ts...)
	<-up
	wg.Wait()
}
