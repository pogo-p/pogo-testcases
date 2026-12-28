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

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	wait := func() { <-ctx.Done() }
	hang := func() { <-never }
	easy := func() {}
	_, _, _ = wait, hang, easy
	var cs []chan int
	for i := 0; i < 3; i++ {
		c := make(chan int)
		cs = append(cs, c)
		wg.Go(func() { <-c })
	}
	<-ctx.Done()
	for _, c := range cs {
		close(c)
	}
	wg.Wait()
}
