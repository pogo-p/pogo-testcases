// want: hangs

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
	for range 2 {
		var in []func()
		for j := range 2 {
			c := make(chan int, 1)
			if j == 0 {
				c <- 1
			}
			in = append(in, func() { <-c })
		}
		each(in)
	}
	<-ctx.Done()
}
