// want: crashes

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	ch := make(chan int, 1)
	x := make(chan int)
	var wg sync.WaitGroup
	go func() {
		<-ctx.Done()
		close(x)
		time.Sleep(20 * time.Millisecond)
		go func() { wg.Add(1); defer wg.Done(); ch <- 1 }()
	}()
	<-x
	wg.Wait()
	close(ch)
	time.Sleep(200 * time.Millisecond)
}
