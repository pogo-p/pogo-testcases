// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var wg sync.WaitGroup
	c0, cancel0 := context.WithCancel(context.Background())
	wg.Go(func() { <-c0.Done() })
	c1, cancel1 := context.WithCancel(context.Background())
	wg.Go(func() { <-c1.Done() })
	c2, cancel2 := context.WithCancel(context.Background())
	wg.Go(func() { <-c2.Done() })
	c3, cancel3 := context.WithCancel(context.Background())
	wg.Go(func() { <-c3.Done() })
	c4, cancel4 := context.WithCancel(context.Background())
	wg.Go(func() { <-c4.Done() })
	c5, cancel5 := context.WithCancel(context.Background())
	wg.Go(func() { <-c5.Done() })
	<-ctx.Done()
	cancel0()
	cancel1()
	cancel2()
	cancel3()
	cancel4()
	cancel5()
	wg.Wait()
}
