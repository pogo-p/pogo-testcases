// want: crashes

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	b, x := make(chan int), make(chan int)
	go func() { <-x; wg.Wait(); close(b) }()
	x <- 1
	wg.Add(1)
	go func() { defer wg.Done(); <-b; close(b) }()
	<-ctx.Done()
}
