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
	var wg sync.WaitGroup
	b := make(chan int, 4)
	c, x := context.WithCancel(context.Background())
	context.AfterFunc(c, func() { wg.Wait(); close(b) })
	<-ctx.Done()
	x()
	time.Sleep(20 * time.Millisecond)
	wg.Add(1)
	go func() { defer wg.Done(); time.Sleep(10 * time.Millisecond); b <- 1 }()
	time.Sleep(200 * time.Millisecond)
}
