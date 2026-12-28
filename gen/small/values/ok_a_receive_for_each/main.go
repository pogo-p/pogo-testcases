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

func gather(ts ...func()) {
	c := make(chan int)
	for _, f := range ts {
		go func() { f(); c <- 1 }()
	}
	for range len(ts) {
		<-c
	}
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	wait := func() { <-ctx.Done() }
	hang := func() { <-never }
	easy := func() {}
	_, _, _ = wait, hang, easy
	gather(easy, easy, easy)
	<-ctx.Done()
}
