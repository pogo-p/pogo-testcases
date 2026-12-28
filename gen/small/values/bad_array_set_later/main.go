// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var a [1]func()
	ts := a[:]
	up := make(chan int)
	var wg sync.WaitGroup
	if len(os.Args) > 3 {
		a[0] = func() { up <- 1 }
	}
	for _, f := range ts {
		if f != nil {
			wg.Go(f)
		}
	}
	<-up
	<-ctx.Done()
}
